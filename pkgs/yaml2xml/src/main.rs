#![cfg_attr(not(debug_assertions), deny(warnings))]

use quick_xml::events::{BytesEnd, BytesStart, BytesText, Event};
use std::io::prelude::*;
use std::{fs, io, process};
use yaml_rust2::{yaml, YamlLoader};

fn create(
    w: &mut quick_xml::Writer<std::io::Cursor<std::vec::Vec<u8>>>,
    mut start_tag: BytesStart,
    end_tag: BytesEnd,
    v: &yaml::Yaml,
) -> io::Result<()> {
    match v {
        yaml::Yaml::Integer(i) => {
            w.write_event(Event::Start(start_tag))?;
            w.write_event(Event::Text(BytesText::new(&i.to_string())))?;
            w.write_event(Event::End(end_tag))?;
        }
        yaml::Yaml::String(s) => {
            w.write_event(Event::Start(start_tag))?;
            w.write_event(Event::Text(BytesText::new(s)))?;
            w.write_event(Event::End(end_tag))?;
        }
        yaml::Yaml::Null => {
            w.write_event(Event::Empty(start_tag))?;
        }
        yaml::Yaml::Real(s) => {
            w.write_event(Event::Start(start_tag))?;
            w.write_event(Event::Text(BytesText::new(s)))?;
            w.write_event(Event::End(end_tag))?;
        }
        yaml::Yaml::Boolean(b) => {
            w.write_event(Event::Start(start_tag))?;
            w.write_event(Event::Text(BytesText::new(&b.to_string())))?;
            w.write_event(Event::End(end_tag))?;
        }
        yaml::Yaml::Array(a) => {
            for i in a {
                create(w, start_tag.clone(), end_tag.clone(), i)?;
            }
        }
        yaml::Yaml::Hash(h) => {
            for (k, v) in h {
                let key = k
                    .as_str()
                    .ok_or_else(|| io::Error::other("wrong YAML key"))?;
                if key.starts_with('@') {
                    let value = v
                        .as_str()
                        .ok_or_else(|| io::Error::other("wrong YAML value"))?;
                    start_tag.push_attribute((key.get(1..).unwrap(), value));
                }
            }
            w.write_event(Event::Start(start_tag))?;
            for (k, v) in h {
                let key = k
                    .as_str()
                    .ok_or_else(|| io::Error::other("wrong YAML key"))?;
                if !key.starts_with('@') {
                    create(w, BytesStart::new(key), BytesEnd::new(key), v)?;
                }
            }
            w.write_event(Event::End(end_tag))?;
        }
        _ => return Err(io::Error::other("wrong YAML type")),
    };
    Ok(())
}

fn gen_xml(root: &str, attrs: &str, yamls: Vec<yaml::Yaml>) -> io::Result<Vec<u8>> {
    let mut writer = quick_xml::Writer::new(io::Cursor::new(Vec::new()));

    let mut root_start = BytesStart::new(root);
    let re = regex::Regex::new(r#"([\w:-]+)="([\w:/\.-]+)""#).unwrap();
    for attr in re.captures_iter(attrs) {
        root_start.push_attribute((&attr[1], &attr[2]))
    }

    if yamls.is_empty() {
        writer.write_event(Event::Empty(root_start))?;
    } else {
        for yaml in yamls {
            create(&mut writer, root_start.clone(), BytesEnd::new(root), &yaml)?;
        }
    }

    Ok(writer.into_inner().into_inner())
}

fn read_file(file: &str) -> Result<String, io::Error> {
    let mut buffer = String::new();
    fs::File::open(file)?.read_to_string(&mut buffer)?;
    Ok(buffer)
}

fn main() {
    let matches = clap::Command::new("yaml2xml")
        .arg(
            clap::Arg::new("INPUT")
                .help("Sets the input file to use")
                .required(true)
                .index(1),
        )
        .arg(clap::Arg::new("root").help("root tag").long("root"))
        .arg(
            clap::Arg::new("attrs")
                .help("attributes for root tag e.g. namespace")
                .long("attrs"),
        )
        .get_matches();
    let value = |id: &str| matches.get_one::<String>(id).map(String::as_str);

    process::exit(match read_file(value("INPUT").unwrap()) {
        Err(e) => {
            eprintln!("could not read file: {:?}", e);
            1
        }
        Ok(buffer) => match YamlLoader::load_from_str(&buffer) {
            Err(e) => {
                eprintln!("file is not a valid YAML: {:?}", e);
                2
            }
            Ok(yamls) => {
                match gen_xml(
                    value("root").unwrap_or("root"),
                    value("attrs").unwrap_or(""),
                    yamls,
                ) {
                    Err(e) => {
                        eprintln!("xml error: {:?}", e);
                        3
                    }
                    Ok(xml) => match io::stdout().write_all(&xml) {
                        Err(e) => {
                            eprintln!("could not write to stdout: {:?}", e);
                            4
                        }
                        Ok(_) => 0,
                    },
                }
            }
        },
    })
}
