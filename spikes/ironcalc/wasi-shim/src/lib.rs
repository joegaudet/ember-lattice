//! A C-ABI over `ironcalc_base` for wasm32-wasip1. Strings cross the boundary as
//! (ptr, len) in UTF-8. A returned string is packed as `(ptr << 32) | len`; the host
//! frees it with `ic_free`. Status codes: 0 = ok, -1 = bad handle or bad UTF-8, -2 = engine error.
use ironcalc_base::Model;
use std::cell::RefCell;

thread_local! {
    static BOOKS: RefCell<Vec<Model<'static>>> = const { RefCell::new(Vec::new()) };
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

fn with_book<T>(h: u32, f: impl FnOnce(&mut Model<'static>) -> Result<T, String>) -> Result<T, i32> {
    BOOKS.with(|b| match b.borrow_mut().get_mut(h as usize) {
        None => Err(-1),
        Some(m) => f(m).map_err(|e| {
            LAST_ERROR.with(|l| *l.borrow_mut() = e);
            -2
        }),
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

/// New empty workbook (locale en, timezone UTC). Returns a handle, or -2.
#[no_mangle]
pub extern "C" fn ic_new() -> i32 {
    match Model::new_empty("book", "en", "UTC", "en") {
        Ok(m) => BOOKS.with(|b| {
            b.borrow_mut().push(m);
            b.borrow().len() as i32 - 1
        }),
        Err(e) => {
            LAST_ERROR.with(|l| *l.borrow_mut() = e);
            -2
        }
    }
}

#[no_mangle]
pub extern "C" fn ic_add_sheet(h: u32, ptr: *const u8, len: usize) -> i32 {
    let Some(name) = read_str(ptr, len) else { return -1 };
    status(with_book(h, |m| m.add_sheet(name)))
}

#[no_mangle]
pub extern "C" fn ic_define_name(h: u32, name_ptr: *const u8, name_len: usize, f_ptr: *const u8, f_len: usize) -> i32 {
    let (Some(name), Some(formula)) = (read_str(name_ptr, name_len), read_str(f_ptr, f_len)) else { return -1 };
    status(with_book(h, |m| m.new_defined_name(name, None, formula)))
}

/// Sets user input (a value or a "=formula"), as typed in a cell. Does not evaluate.
#[no_mangle]
pub extern "C" fn ic_set(h: u32, sheet: u32, row: i32, col: i32, ptr: *const u8, len: usize) -> i32 {
    let Some(input) = read_str(ptr, len) else { return -1 };
    status(with_book(h, |m| m.set_user_input(sheet, row, col, input.to_string())))
}

#[no_mangle]
pub extern "C" fn ic_evaluate(h: u32) -> i32 {
    status(with_book(h, |m| {
        m.evaluate();
        Ok(())
    }))
}

/// The formatted cell value, as a packed string. 0 on error.
#[no_mangle]
pub extern "C" fn ic_get(h: u32, sheet: u32, row: i32, col: i32) -> u64 {
    with_book(h, |m| m.get_formatted_cell_value(sheet, row, col)).map(give_str).unwrap_or(0)
}

#[no_mangle]
pub extern "C" fn ic_last_error() -> u64 {
    give_str(LAST_ERROR.with(|l| l.borrow().clone()))
}

/// The raw cell value as a typed string: "n:<f64 bits in hex>", "s:<text>", "b:<bool>" or "".
/// The f64 bits let hosts check that results are bit-identical, not only equal after format.
#[no_mangle]
pub extern "C" fn ic_get_raw(h: u32, sheet: u32, row: i32, col: i32) -> u64 {
    use ironcalc_base::cell::CellValue;
    with_book(h, |m| m.get_cell_value_by_index(sheet, row, col))
        .map(|v| match v {
            CellValue::None => String::new(),
            CellValue::String(s) => format!("s:{s}"),
            CellValue::Number(n) => format!("n:{:016x}", n.to_bits()),
            CellValue::Boolean(b) => format!("b:{b}"),
        })
        .map(give_str)
        .unwrap_or(0)
}
