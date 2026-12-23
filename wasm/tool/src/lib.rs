//! What every tool of the kit shares.
//!
//! Ahto Term writes the input (JSON) into the tool's memory, calls it, and reads JSON back.
//! `tool!(answer)` makes the two functions that it calls; `answer` is yours:
//!
//! ```ignore
//! tool::tool!(answer);
//! fn answer(input: &tool::Value) -> tool::Value { ... }
//! ```
//!
//! Ahto Term gives one call 500 million units of work. It counts the whole body of a loop each time
//! round, also the branches that are not taken. So what is rare inside a loop stands in a function
//! of its own, marked `#[inline(never)]`: that made these tools up to ten times cheaper.
//!
//! A tool has no network, no clock and no files. With `read` in its tool.toml it can call
//! `read` for the files that are named there.

pub mod diff;

pub use serde_json::{json, Value};

/// Makes the exports `ahto_alloc` and `ahto_call` around a function from JSON to JSON.
#[macro_export]
macro_rules! tool {
    ($answer:path) => {
        #[no_mangle]
        pub extern "C" fn ahto_alloc(len: i32) -> i32 {
            $crate::alloc(len)
        }
        #[no_mangle]
        pub extern "C" fn ahto_call(ptr: i32, len: i32) -> i64 {
            $crate::call(ptr, len, $answer)
        }
    };
}

/// Room for `len` bytes. It is never given back: each call runs in a fresh copy of the module.
pub fn alloc(len: i32) -> i32 {
    Box::leak(vec![0u8; len.max(0) as usize].into_boxed_slice()).as_mut_ptr() as i32
}

/// Reads the input, asks `answer`, and returns where the output is: address and length in one number.
pub fn call(ptr: i32, len: i32, answer: fn(&Value) -> Value) -> i64 {
    // SAFETY: Ahto Term wrote `len` bytes at `ptr`, which came from `alloc`.
    let input = unsafe { std::slice::from_raw_parts(ptr as *const u8, len as usize) };
    let out = match serde_json::from_slice(input) {
        Ok(input) => answer(&input),
        Err(why) => json!({ "ok": false, "reason": format!("the input is not JSON ({why})") }),
    };
    place(out.to_string().into_bytes())
}

fn place(bytes: Vec<u8>) -> i64 {
    let bytes = Box::leak(bytes.into_boxed_slice());
    ((bytes.as_ptr() as i64) << 32) | bytes.len() as i64
}

#[cfg(target_arch = "wasm32")]
#[link(wasm_import_module = "ahto")]
extern "C" {
    #[link_name = "read"]
    fn host_read(ptr: i32, len: i32) -> i64;
}

#[cfg(target_arch = "wasm32")]
fn ask(host: unsafe extern "C" fn(i32, i32) -> i64, text: &str) -> Value {
    // SAFETY: the host reads `text` and writes its answer into memory from `ahto_alloc`.
    let bytes = unsafe {
        let at = host(text.as_ptr() as i32, text.len() as i32);
        std::slice::from_raw_parts((at >> 32) as *const u8, (at & 0xffff_ffff) as usize)
    };
    serde_json::from_slice(bytes).unwrap_or(Value::Null)
}

/// The text of one file of the project; None when there is no such file.
/// The tool needs `read` for it in tool.toml. Outside of WebAssembly, in the tests, there are none.
#[cfg(not(target_arch = "wasm32"))]
pub fn read(_path: &str) -> Result<Option<String>, String> {
    Ok(None)
}
#[cfg(target_arch = "wasm32")]
pub fn read(path: &str) -> Result<Option<String>, String> {
    let file = ask(host_read, path);
    if let Some(text) = file["text"].as_str() {
        return Ok(Some(text.to_string()));
    }
    // The host says "no such file" in the person's language, so compare with a file that is
    // surely not there. `list` would know it too, but it walks through the whole project.
    let missing = ask(host_read, &format!("{path}.not-there"));
    if file["error"] == missing["error"] {
        return Ok(None);
    }
    Err(file["error"].as_str().unwrap_or("no reason given").to_string())
}

/// `*` and `?` inside one part of a path, `**` for any number of parts.
pub fn glob(pattern: &str, path: &str) -> bool {
    fn part(p: &[u8], s: &[u8]) -> bool {
        match (p.first(), s.first()) {
            (None, None) => true,
            (Some(b'*'), _) => part(&p[1..], s) || (!s.is_empty() && part(p, &s[1..])),
            (Some(b'?'), Some(_)) => part(&p[1..], &s[1..]),
            (Some(a), Some(b)) if a == b => part(&p[1..], &s[1..]),
            _ => false,
        }
    }
    fn parts(p: &[&str], s: &[&str]) -> bool {
        match (p.first(), s.first()) {
            (None, None) => true,
            (Some(&"**"), _) => parts(&p[1..], s) || (!s.is_empty() && parts(p, &s[1..])),
            (Some(a), Some(b)) => part(a.as_bytes(), b.as_bytes()) && parts(&p[1..], &s[1..]),
            _ => false,
        }
    }
    parts(&pattern.split('/').collect::<Vec<_>>(), &path.split('/').collect::<Vec<_>>())
}

/// "one thing", or "one thing (and 3 more)": the first is enough to start, and the sentence stays short.
pub fn first_and_more(problems: &[String]) -> String {
    match problems {
        [] => String::new(),
        [one] => one.clone(),
        [one, rest @ ..] => format!("{one} (and {} more)", rest.len()),
    }
}

#[cfg(test)]
mod tests {
    use super::glob;

    #[test]
    fn globs() {
        assert!(glob("tests/**", "tests/a/b.txt") && glob("**/*.pem", "a.pem") && glob("a?c", "abc") && glob("**", "x/y"));
        assert!(!glob("tests/*", "tests/a/b.txt") && !glob("*.pem", "a/b.pem") && !glob("a", "ab"));
    }
}
