#![cfg_attr(not(debug_assertions), deny(warnings))]
#![allow(non_snake_case)]

use sha2::Digest;

fn hash(path: &str) -> Result<String, std::io::Error> {
    let file = std::fs::File::open(path)?;
    let mmap = unsafe { memmap2::Mmap::map(&file)? };
    Ok(hex::encode(sha2::Sha256::digest(&mmap[..])))
}

fn get_mime_type(path: &str) -> String {
    let output = std::process::Command::new(env!("FILE_PATH"))
        .arg("--mime-type")
        .arg("--dereference")
        .arg("--brief")
        .arg(path)
        .output()
        .expect("'file' failed to execute");
    match output.status.code() {
        Some(code) => {
            if code == 0 {
                String::from_utf8(output.stdout).unwrap()
            } else {
                panic!(
                    "'file' failed with error code {} and message {}",
                    code,
                    String::from_utf8(output.stderr).unwrap()
                )
            }
        }
        None => panic!("'file' terminated by signal"),
    }
}

fn dir(path: &str) -> &str {
    std::path::Path::new(path)
        .file_name()
        .and_then(|name| {
            if name == "object" {
                Some("objects")
            } else if name == "annotation.xml" {
                Some("annotations")
            } else {
                None
            }
        })
        .unwrap_or("entities")
}

fn main() {
    let re = regex::Regex::new("[a-z]+/([a-z]+)").unwrap();
    let store = std::env::var_os("DOCDIR_STORE_PATH")
        .unwrap_or_else(|| std::ffi::OsString::from("."))
        .into_string()
        .unwrap();

    std::env::args()
        .skip(1)
        .map(|path| {
            let dir_base = dir(&path);
            let dir = format!("{}/{}", store, dir_base);
            let hash = hash(&path).unwrap();
            let dest = if dir_base == "objects" {
                let mime_type = get_mime_type(&path);
                let suffix = re
                    .captures(mime_type.as_str())
                    .unwrap()
                    .get(1)
                    .unwrap()
                    .as_str();
                format!("{}/{}.{}", dir, hash, suffix)
            } else {
                format!("{}/{}", dir, hash)
            };
            (path, dest)
        })
        .for_each(|(src, dest)| {
            println!("{}", dest);
            std::fs::hard_link(src, dest)
                .or_else(|e| {
                    if e.kind() == std::io::ErrorKind::AlreadyExists {
                        Ok(())
                    } else {
                        Err(e)
                    }
                })
                .unwrap();
        });
}
