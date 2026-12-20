#![cfg_attr(not(debug_assertions), deny(warnings))]

fn main() {
    std::process::exit(match serde_norway::from_reader(std::io::stdin()) {
        Ok::<serde_norway::Value, _>(v) => match serde_json::to_writer(std::io::stdout(), &v) {
            Ok(_) => 0,
            Err(e) => {
                eprintln!("{:?}", e);
                2
            }
        },
        Err(e) => {
            eprintln!("{:?}", e);
            1
        }
    })
}
