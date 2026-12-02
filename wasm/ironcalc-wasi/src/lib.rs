//! A C ABI over `ironcalc_base` for wasm32-wasip1 (ADR 0007, ADR 0020). Strings cross the
//! boundary as (ptr, len) in UTF-8. A returned string is packed as `(ptr << 32) | len`; the host
//! frees it with `ic_free`. Status codes: 0 = ok, -1 = bad handle or bad UTF-8, -2 = engine error.
//!
//! The logic is in [`Book`], a safe type that the unit tests call on the host. The `ic_*`
//! exports are thin wrappers over it.
use std::cell::RefCell;

mod book;
pub use book::Book;

thread_local! {
    static BOOKS: RefCell<Vec<Option<Book>>> = const { RefCell::new(Vec::new()) };
    static LAST_ERROR: RefCell<String> = const { RefCell::new(String::new()) };
}

fn read_str<'a>(ptr: *const u8, len: usize) -> Option<&'a str> {
    // SAFETY: the host passes a buffer it got from `ic_alloc` and filled with `len` bytes.
    std::str::from_utf8(unsafe { std::slice::from_raw_parts(ptr, len) }).ok()
}

fn give_str(s: String) -> u64 {
    let b = s.into_bytes().into_boxed_slice();
    let len = b.len() as u64;
    let ptr = Box::into_raw(b) as *mut u8 as u64;
    (ptr << 32) | len
}

fn fail(e: String) -> i32 {
    LAST_ERROR.with(|l| *l.borrow_mut() = e);
    -2
}

fn with_book<T>(h: u32, f: impl FnOnce(&mut Book) -> Result<T, String>) -> Result<T, i32> {
    BOOKS.with(|b| match b.borrow_mut().get_mut(h as usize).and_then(Option::as_mut) {
        None => Err(-1),
        Some(book) => f(book).map_err(fail),
    })
}

fn status(r: Result<(), i32>) -> i32 {
    r.err().unwrap_or(0)
}

#[no_mangle]
pub extern "C" fn ic_alloc(len: usize) -> *mut u8 {
    Box::into_raw(vec![0u8; len].into_boxed_slice()) as *mut u8
}

#[no_mangle]
pub extern "C" fn ic_free(ptr: *mut u8, len: usize) {
    // SAFETY: ptr and len come from `ic_alloc` or `give_str`, both boxed slices.
    drop(unsafe { Box::from_raw(std::ptr::slice_from_raw_parts_mut(ptr, len)) });
}

/// New empty workbook (locale en, timezone UTC) with one sheet, "Sheet1". Returns a handle, or -2.
#[no_mangle]
pub extern "C" fn ic_new() -> i32 {
    match Book::new() {
        Ok(book) => BOOKS.with(|b| {
            let mut books = b.borrow_mut();
            books.push(Some(book));
            books.len() as i32 - 1
        }),
        Err(e) => fail(e),
    }
}

/// Frees the workbook of a handle. The handle is not used again.
#[no_mangle]
pub extern "C" fn ic_close(h: u32) -> i32 {
    BOOKS.with(|b| match b.borrow_mut().get_mut(h as usize) {
        Some(slot @ Some(_)) => {
            *slot = None;
            0
        }
        _ => -1,
    })
}

#[no_mangle]
pub extern "C" fn ic_add_sheet(h: u32, ptr: *const u8, len: usize) -> i32 {
    let Some(name) = read_str(ptr, len) else { return -1 };
    status(with_book(h, |b| b.add_sheet(name)))
}

#[no_mangle]
pub extern "C" fn ic_rename_sheet(h: u32, sheet: u32, ptr: *const u8, len: usize) -> i32 {
    let Some(name) = read_str(ptr, len) else { return -1 };
    status(with_book(h, |b| b.rename_sheet(sheet, name)))
}

#[no_mangle]
pub extern "C" fn ic_remove_sheet(h: u32, sheet: u32) -> i32 {
    status(with_book(h, |b| b.remove_sheet(sheet)))
}

#[no_mangle]
pub extern "C" fn ic_define_name(h: u32, name_ptr: *const u8, name_len: usize, f_ptr: *const u8, f_len: usize) -> i32 {
    let (Some(name), Some(formula)) = (read_str(name_ptr, name_len), read_str(f_ptr, f_len)) else { return -1 };
    status(with_book(h, |b| b.set_name(name, Some(formula))))
}

/// Sets user input (a value or a "=formula"), as typed in a cell. "" clears the cell. Does not
/// evaluate.
#[no_mangle]
pub extern "C" fn ic_set(h: u32, sheet: u32, row: i32, col: i32, ptr: *const u8, len: usize) -> i32 {
    let Some(input) = read_str(ptr, len) else { return -1 };
    status(with_book(h, |b| b.set(sheet, row, col, input)))
}

/// Inserts `count` rows before 1-based row `at`.
#[no_mangle]
pub extern "C" fn ic_insert_rows(h: u32, sheet: u32, at: i32, count: i32) -> i32 {
    status(with_book(h, |b| b.insert_rows(sheet, at, count)))
}

/// Inserts `count` columns before 1-based column `at`.
#[no_mangle]
pub extern "C" fn ic_insert_cols(h: u32, sheet: u32, at: i32, count: i32) -> i32 {
    status(with_book(h, |b| b.insert_cols(sheet, at, count)))
}

/// Deletes `count` rows from 1-based row `at`.
#[no_mangle]
pub extern "C" fn ic_delete_rows(h: u32, sheet: u32, at: i32, count: i32) -> i32 {
    status(with_book(h, |b| b.delete_rows(sheet, at, count)))
}

/// Deletes `count` columns from 1-based column `at`.
#[no_mangle]
pub extern "C" fn ic_delete_cols(h: u32, sheet: u32, at: i32, count: i32) -> i32 {
    status(with_book(h, |b| b.delete_cols(sheet, at, count)))
}

#[no_mangle]
pub extern "C" fn ic_evaluate(h: u32) -> i32 {
    status(with_book(h, |b| {
        b.model_mut().evaluate();
        Ok(())
    }))
}

/// The formatted cell value, as a packed string. 0 on error.
#[no_mangle]
pub extern "C" fn ic_get(h: u32, sheet: u32, row: i32, col: i32) -> u64 {
    with_book(h, |b| b.model().get_formatted_cell_value(sheet, row, col)).map(give_str).unwrap_or(0)
}

/// The typed cell value (see [`Book::typed`]), as a packed string. 0 on error.
#[no_mangle]
pub extern "C" fn ic_get_raw(h: u32, sheet: u32, row: i32, col: i32) -> u64 {
    with_book(h, |b| b.typed(sheet, row, col)).map(give_str).unwrap_or(0)
}

/// The IronCalc cell type code: 1 number (also an empty cell), 2 text, 4 boolean, 16 error,
/// 64 array, 128 compound. -1 or -2 on error.
#[no_mangle]
pub extern "C" fn ic_cell_type(h: u32, sheet: u32, row: i32, col: i32) -> i32 {
    with_book(h, |b| b.model().get_cell_type(sheet, row, col).map(|t| t as i32)).unwrap_or_else(|e| e)
}

/// Applies a JSON array of ops, evaluates, and gives the changed cells as a packed JSON string
/// (see [`Book::apply_batch`]). 0 on error; then `ic_last_error` has the reason.
#[no_mangle]
pub extern "C" fn ic_apply_batch(h: u32, ptr: *const u8, len: usize) -> u64 {
    let Some(json) = read_str(ptr, len) else {
        LAST_ERROR.with(|l| *l.borrow_mut() = "the batch is not UTF-8".to_string());
        return 0;
    };
    with_book(h, |b| b.apply_batch(json)).map(give_str).unwrap_or(0)
}

#[no_mangle]
pub extern "C" fn ic_last_error() -> u64 {
    give_str(LAST_ERROR.with(|l| l.borrow().clone()))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ic_close_frees_a_handle_once_and_keeps_the_other_handles() {
        let (a, b) = (ic_new(), ic_new());
        assert_eq!(ic_close(a as u32), 0);
        assert_eq!(ic_close(a as u32), -1);
        assert_eq!(ic_evaluate(a as u32), -1);
        assert_eq!(ic_insert_rows(b as u32, 0, 1, 1), 0);
        assert_eq!(ic_close(b as u32), 0);
    }

    #[test]
    fn ic_cell_type_gives_the_ironcalc_type_codes() {
        let h = ic_new() as u32;
        for (row, input) in [(1, "=NA()"), (2, "'text"), (3, "TRUE"), (4, "4")] {
            assert_eq!(ic_set(h, 0, row, 1, input.as_ptr(), input.len()), 0);
        }
        assert_eq!(ic_evaluate(h), 0);
        let types: Vec<i32> = (1..=4).map(|row| ic_cell_type(h, 0, row, 1)).collect();
        assert_eq!(types, [16, 2, 4, 1]);
        assert_eq!(ic_cell_type(h, 9, 1, 1), -2);
        assert_eq!(ic_close(h), 0);
    }
}
