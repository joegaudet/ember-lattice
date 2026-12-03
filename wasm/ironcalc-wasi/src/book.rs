//! One IronCalc workbook and the last values that the host read from it.
use ironcalc_base::cell::CellValue;
use ironcalc_base::expressions::types::Area;
use ironcalc_base::types::{Cell, CellType};
use ironcalc_base::Model;
use serde_json::Value;
use std::collections::HashMap;

type Key = (u32, i32, i32);

/// A workbook. Rows and columns are 1-based, sheets are 0-based, as in IronCalc.
///
/// `last` holds the typed value of each cell that the last [`Book::apply_batch`] gave. Insert,
/// delete and remove calls move its keys with the cells, so the next batch gives only the cells
/// whose value changed.
pub struct Book {
    model: Model<'static>,
    last: HashMap<Key, String>,
}

impl Book {
    pub fn new() -> Result<Book, String> {
        let model = Model::new_empty("book", "en", "UTC", "en")?;
        Ok(Book { model, last: HashMap::new() })
    }

    pub fn model(&self) -> &Model<'static> {
        &self.model
    }

    pub fn model_mut(&mut self) -> &mut Model<'static> {
        &mut self.model
    }

    /// Sets user input, as typed in a cell. An empty input clears the cell.
    pub fn set(&mut self, sheet: u32, row: i32, col: i32, input: &str) -> Result<(), String> {
        if input.is_empty() {
            let area = Area { sheet, row, column: col, width: 1, height: 1 };
            return self.model.range_clear_contents(&area);
        }
        self.model.set_user_input(sheet, row, col, input.to_string())
    }

    pub fn insert_rows(&mut self, sheet: u32, at: i32, count: i32) -> Result<(), String> {
        self.model.insert_rows(sheet, at, count)?;
        self.shift(sheet, true, at, count);
        Ok(())
    }

    pub fn insert_cols(&mut self, sheet: u32, at: i32, count: i32) -> Result<(), String> {
        self.model.insert_columns(sheet, at, count)?;
        self.shift(sheet, false, at, count);
        Ok(())
    }

    pub fn delete_rows(&mut self, sheet: u32, at: i32, count: i32) -> Result<(), String> {
        self.model.delete_rows(sheet, at, count)?;
        self.shift(sheet, true, at, -count);
        Ok(())
    }

    pub fn delete_cols(&mut self, sheet: u32, at: i32, count: i32) -> Result<(), String> {
        self.model.delete_columns(sheet, at, count)?;
        self.shift(sheet, false, at, -count);
        Ok(())
    }

    /// Adds a sheet after the last one.
    pub fn add_sheet(&mut self, name: &str) -> Result<(), String> {
        self.model.add_sheet(name)
    }

    pub fn rename_sheet(&mut self, sheet: u32, name: &str) -> Result<(), String> {
        self.model.rename_sheet_by_index(sheet, name)
    }

    pub fn remove_sheet(&mut self, sheet: u32) -> Result<(), String> {
        self.model.delete_sheet(sheet)?;
        self.last = std::mem::take(&mut self.last)
            .into_iter()
            .filter(|((s, _, _), _)| *s != sheet)
            .map(|((s, r, c), v)| ((if s > sheet { s - 1 } else { s }, r, c), v))
            .collect();
        Ok(())
    }

    /// Adds, changes or (with `None`) deletes a workbook-scoped defined name.
    pub fn set_name(&mut self, name: &str, formula: Option<&str>) -> Result<(), String> {
        let exists = self
            .model
            .get_defined_name_list()
            .iter()
            .any(|(n, scope, _)| scope.is_none() && n.eq_ignore_ascii_case(name));
        match (formula, exists) {
            (None, true) => self.model.delete_defined_name(name, None),
            (None, false) => Ok(()),
            (Some(f), true) => self.model.update_defined_name(name, None, name, None, f),
            (Some(f), false) => self.model.new_defined_name(name, None, f),
        }
    }

    /// The typed value of a cell: "n:<f64 bits in hex>", "s:<text>", "b:<bool>", "e:<error>" or
    /// "" for an empty cell. The f64 bits let hosts check that results are bit-identical.
    pub fn typed(&self, sheet: u32, row: i32, col: i32) -> Result<String, String> {
        let kind = self.model.get_cell_type(sheet, row, col)?;
        Ok(match self.model.get_cell_value_by_index(sheet, row, col)? {
            CellValue::None => String::new(),
            CellValue::String(s) if kind == CellType::ErrorValue => format!("e:{s}"),
            CellValue::String(s) => format!("s:{s}"),
            CellValue::Number(n) => format!("n:{:016x}", n.to_bits()),
            CellValue::Boolean(b) => format!("b:{b}"),
        })
    }

    /// Applies a JSON array of ops, evaluates once and gives the cells whose typed value changed
    /// since the last call, as a JSON array of `[sheet, row, col, typed]`, sorted. A cell that
    /// became empty has the typed value "". The ops (`sheet` 0-based, `row`, `col` and `at`
    /// 1-based):
    ///
    /// - `{"op":"set","sheet","row","col","input"}`
    /// - `{"op":"insertRows"|"insertCols"|"deleteRows"|"deleteCols","sheet","at","count"}`
    /// - `{"op":"addSheet","name"}`, `{"op":"renameSheet","sheet","name"}`, `{"op":"removeSheet","sheet"}`
    /// - `{"op":"setName","name","formula"}` (`formula` null deletes the name)
    ///
    /// On an error, the ops before the bad op stay applied: the host loads the doc again.
    pub fn apply_batch(&mut self, json: &str) -> Result<String, String> {
        let ops: Vec<Value> = serde_json::from_str(json).map_err(|e| format!("bad batch: {e}"))?;
        for op in &ops {
            self.apply_op(op)?;
        }
        self.model.evaluate();
        self.diff()
    }

    fn apply_op(&mut self, op: &Value) -> Result<(), String> {
        let sheet = || field(op, "sheet").map(|v| v as u32);
        let int = |key| field(op, key).map(|v| v as i32);
        let text = |key| op[key].as_str().ok_or_else(|| format!("{key} is not a string in {op}"));
        match op["op"].as_str().unwrap_or_default() {
            "set" => self.set(sheet()?, int("row")?, int("col")?, text("input")?),
            "insertRows" => self.insert_rows(sheet()?, int("at")?, int("count")?),
            "insertCols" => self.insert_cols(sheet()?, int("at")?, int("count")?),
            "deleteRows" => self.delete_rows(sheet()?, int("at")?, int("count")?),
            "deleteCols" => self.delete_cols(sheet()?, int("at")?, int("count")?),
            "addSheet" => self.add_sheet(text("name")?),
            "renameSheet" => self.rename_sheet(sheet()?, text("name")?),
            "removeSheet" => self.remove_sheet(sheet()?),
            "setName" => self.set_name(text("name")?, op["formula"].as_str()),
            _ => Err(format!("unknown op: {}", op["op"])),
        }
    }

    /// Moves the keys of `last` after an insert (`delta` > 0) or a delete (`delta` < 0) at `at`.
    fn shift(&mut self, sheet: u32, rows: bool, at: i32, delta: i32) {
        self.last = std::mem::take(&mut self.last)
            .into_iter()
            .filter_map(|((s, r, c), v)| {
                let p = if rows { r } else { c };
                if s != sheet || p < at {
                    return Some(((s, r, c), v));
                }
                if delta < 0 && p < at - delta {
                    return None;
                }
                let moved = p + delta;
                Some(((s, if rows { moved } else { r }, if rows { c } else { moved }), v))
            })
            .collect();
    }

    fn diff(&mut self) -> Result<String, String> {
        let mut now = HashMap::with_capacity(self.last.len());
        for (index, sheet) in self.model.workbook.worksheets.iter().enumerate() {
            for (row, col, cell) in sheet.sheet_data.cells() {
                // A spill cell is not content that the host set.
                if matches!(*cell, Cell::SpillCell { .. }) {
                    continue;
                }
                let value = self.typed(index as u32, row, col)?;
                if !value.is_empty() {
                    now.insert((index as u32, row, col), value);
                }
            }
        }
        let mut changes: Vec<(u32, i32, i32, &str)> = now
            .iter()
            .filter(|(k, v)| self.last.get(*k) != Some(*v))
            .map(|(&(s, r, c), v)| (s, r, c, v.as_str()))
            .chain(self.last.keys().filter(|k| !now.contains_key(*k)).map(|&(s, r, c)| (s, r, c, "")))
            .collect();
        changes.sort_unstable();
        let out = serde_json::to_string(&changes).map_err(|e| e.to_string())?;
        self.last = now;
        Ok(out)
    }
}

fn field(op: &Value, key: &str) -> Result<i64, String> {
    op[key].as_i64().ok_or_else(|| format!("{key} is not an integer in {op}"))
}

#[cfg(test)]
mod tests {
    use super::Book;

    fn book(json: &str) -> (Book, String) {
        let mut b = Book::new().unwrap();
        let out = b.apply_batch(json).unwrap();
        (b, out)
    }

    fn num(n: f64) -> String {
        format!("n:{:016x}", n.to_bits())
    }

    #[test]
    fn apply_batch_sets_cells_evaluates_and_gives_every_value_on_the_first_call() {
        let (_, out) = book(
            r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"2"},
                {"op":"set","sheet":0,"row":2,"col":1,"input":"=A1*3"}]"#,
        );
        assert_eq!(out, format!(r#"[[0,1,1,"{}"],[0,2,1,"{}"]]"#, num(2.0), num(6.0)));
    }

    #[test]
    fn apply_batch_gives_only_the_cells_that_changed() {
        let (mut b, _) = book(
            r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"2"},
                {"op":"set","sheet":0,"row":1,"col":2,"input":"7"},
                {"op":"set","sheet":0,"row":2,"col":1,"input":"=A1*3"}]"#,
        );
        let out = b.apply_batch(r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"4"}]"#).unwrap();
        assert_eq!(out, format!(r#"[[0,1,1,"{}"],[0,2,1,"{}"]]"#, num(4.0), num(12.0)));
        assert_eq!(b.apply_batch("[]").unwrap(), "[]");
    }

    #[test]
    fn an_empty_input_clears_the_cell_and_gives_an_empty_value() {
        let (mut b, _) = book(r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"2"}]"#);
        let out = b.apply_batch(r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":""}]"#).unwrap();
        assert_eq!(out, r#"[[0,1,1,""]]"#);
        assert_eq!(b.typed(0, 1, 1).unwrap(), "");
    }

    #[test]
    fn typed_tells_text_booleans_and_errors_apart() {
        let (b, _) = book(
            r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"'#N/A"},
                {"op":"set","sheet":0,"row":2,"col":1,"input":"=NA()"},
                {"op":"set","sheet":0,"row":3,"col":1,"input":"TRUE"},
                {"op":"set","sheet":0,"row":4,"col":1,"input":"'hi"}]"#,
        );
        let got: Vec<String> = (1..=4).map(|r| b.typed(0, r, 1).unwrap()).collect();
        assert_eq!(got, ["s:#N/A", "e:#N/A", "b:true", "s:hi"]);
    }

    #[test]
    fn insert_rows_moves_cells_and_refs_down() {
        let (mut b, _) = book(
            r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"2"},
                {"op":"set","sheet":0,"row":2,"col":1,"input":"=A1*3"}]"#,
        );
        b.insert_rows(0, 1, 2).unwrap();
        let out = b.apply_batch(r#"[{"op":"set","sheet":0,"row":3,"col":1,"input":"5"}]"#).unwrap();
        // The cells moved with the rows, so only the edit and its formula changed.
        assert_eq!(out, format!(r#"[[0,3,1,"{}"],[0,4,1,"{}"]]"#, num(5.0), num(15.0)));
    }

    #[test]
    fn insert_cols_moves_cells_and_refs_right() {
        let (mut b, _) = book(
            r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"2"},
                {"op":"set","sheet":0,"row":1,"col":2,"input":"=A1+1"}]"#,
        );
        let out = b.apply_batch(r#"[{"op":"insertCols","sheet":0,"at":2,"count":1}]"#).unwrap();
        assert_eq!(out, "[]");
        assert_eq!(b.typed(0, 1, 3).unwrap(), num(3.0));
        assert_eq!(b.typed(0, 1, 2).unwrap(), "");
    }

    #[test]
    fn delete_rows_drops_the_cells_and_moves_the_rest_up() {
        let (mut b, _) = book(
            r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"2"},
                {"op":"set","sheet":0,"row":2,"col":1,"input":"9"},
                {"op":"set","sheet":0,"row":3,"col":1,"input":"=A1*3"}]"#,
        );
        b.delete_rows(0, 2, 1).unwrap();
        // A deleted cell is not a change; the moved formula keeps its value.
        assert_eq!(b.apply_batch("[]").unwrap(), "[]");
        assert_eq!(b.typed(0, 2, 1).unwrap(), num(6.0));
    }

    #[test]
    fn delete_cols_drops_the_cells_and_refs_to_them_give_ref_errors() {
        let (mut b, _) = book(
            r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"2"},
                {"op":"set","sheet":0,"row":1,"col":2,"input":"7"},
                {"op":"set","sheet":0,"row":1,"col":3,"input":"=B1+1"}]"#,
        );
        let out = b.apply_batch(r#"[{"op":"deleteCols","sheet":0,"at":2,"count":1}]"#).unwrap();
        assert_eq!(out, r#"[[0,1,2,"e:#REF!"]]"#);
    }

    #[test]
    fn rename_sheet_changes_the_name_that_formulas_use() {
        let (mut b, _) = book(
            r#"[{"op":"renameSheet","sheet":0,"name":"Costs"},
                {"op":"set","sheet":0,"row":1,"col":1,"input":"4"},
                {"op":"set","sheet":0,"row":1,"col":2,"input":"=Costs!A1*2"}]"#,
        );
        b.rename_sheet(0, "Totals").unwrap();
        let out = b.apply_batch(r#"[{"op":"set","sheet":0,"row":2,"col":1,"input":"=INDIRECT(\"Totals!A1\")"}]"#).unwrap();
        assert_eq!(out, format!(r#"[[0,2,1,"{}"]]"#, num(4.0)));
        assert!(b.rename_sheet(0, "bad[name").is_err());
    }

    #[test]
    fn add_and_remove_sheet_keep_the_other_sheets_and_their_values() {
        let (mut b, _) = book(
            r#"[{"op":"addSheet","name":"Two"},
                {"op":"addSheet","name":"Three"},
                {"op":"set","sheet":1,"row":1,"col":1,"input":"1"},
                {"op":"set","sheet":2,"row":1,"col":1,"input":"3"}]"#,
        );
        let out = b.apply_batch(r#"[{"op":"removeSheet","sheet":1}]"#).unwrap();
        assert_eq!(out, "[]");
        assert_eq!(b.typed(1, 1, 1).unwrap(), num(3.0));
    }

    #[test]
    fn set_name_adds_changes_and_deletes_a_defined_name() {
        let (mut b, _) = book(
            r#"[{"op":"set","sheet":0,"row":1,"col":1,"input":"2"},
                {"op":"set","sheet":0,"row":2,"col":1,"input":"5"},
                {"op":"setName","name":"Rate","formula":"Sheet1!$A$1"},
                {"op":"set","sheet":0,"row":3,"col":1,"input":"=Rate*10"}]"#,
        );
        assert_eq!(b.typed(0, 3, 1).unwrap(), num(20.0));
        let out = b.apply_batch(r#"[{"op":"setName","name":"rate","formula":"Sheet1!$A$2"}]"#).unwrap();
        assert_eq!(out, format!(r#"[[0,3,1,"{}"]]"#, num(50.0)));
        let out = b.apply_batch(r#"[{"op":"setName","name":"Rate","formula":null}]"#).unwrap();
        assert_eq!(out, r#"[[0,3,1,"e:#NAME?"]]"#);
    }

    #[test]
    fn apply_batch_refuses_an_unknown_op_or_bad_json() {
        let mut b = Book::new().unwrap();
        assert!(b.apply_batch(r#"[{"op":"explode"}]"#).unwrap_err().contains("explode"));
        assert!(b.apply_batch("{").is_err());
        assert!(b.apply_batch(r#"[{"op":"set","sheet":9,"row":1,"col":1,"input":"1"}]"#).is_err());
    }
}
