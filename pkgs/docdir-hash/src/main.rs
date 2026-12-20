#![cfg_attr(not(debug_assertions), deny(warnings))]
#![allow(non_snake_case)]

use sha2::Digest;
use std::io::Write;

fn hash(path: &str) -> Result<String, std::io::Error> {
    let file = std::fs::File::open(path)?;
    let mmap = unsafe { memmap2::Mmap::map(&file)? };
    Ok(hex::encode(sha2::Sha256::digest(&mmap[..])))
}

fn main() {
    let matches = clap::Command::new("docdir-hash")
        .arg(clap::Arg::new("sep").default_value(" ").long("sep"))
        .arg(clap::Arg::new("files").index(1).num_args(1..))
        .get_matches();

    let sep = matches.get_one::<String>("sep").unwrap();
    let hashes: Vec<String> = matches
        .get_many::<String>("files")
        .unwrap()
        .map(|path| hash(path).unwrap())
        .collect();
    std::io::stdout()
        .lock()
        .write_all(hashes.join(sep).as_bytes())
        .unwrap();
}
