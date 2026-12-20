#![cfg_attr(not(debug_assertions), deny(warnings))]

use quick_xml::events::{BytesEnd, BytesStart, BytesText, Event};
use std::io::prelude::*;
use std::{fs, io, process};
use yaml_rust::{yaml, YamlLoader};

fn create(
    w: &mut quick_xml::Writer<std::io::Cursor<std::vec::Vec<u8>>>,
    mut start_tag: quick_xml::events::BytesStart,
    end_tag: quick_xml::events::BytesEnd,
    v: &yaml::Yaml,
) -> std::result::Result<(), quick_xml::Error> {
    match v {
        yaml::Yaml::Integer(i) => {
            w.write_event(Event::Start(start_tag))?;
            w.write(&Vec::from(i.to_string()))?;
            w.write_event(Event::End(end_tag))?;
        }
        yaml::Yaml::String(s) => {
            w.write_event(Event::Start(start_tag))?;
            w.write_event(Event::Text(BytesText::from_plain_str(s)))?;
            w.write_event(Event::End(end_tag))?;
        }
        yaml::Yaml::Null => {
            w.write_event(Event::Empty(start_tag))?;
        }
        yaml::Yaml::Real(s) => {
            w.write_event(Event::Start(start_tag))?;
            w.write_event(Event::Text(BytesText::from_plain_str(s)))?;
            w.write_event(Event::End(end_tag))?;
        }
        yaml::Yaml::Boolean(b) => {
            w.write_event(Event::Start(start_tag))?;
            w.write(&Vec::from(b.to_string()))?;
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
                    .ok_or_else(|| quick_xml::Error::Io(io::Error::other("wrong YAML key")))?;
                if key.starts_with('@') {
                    let value = v.as_str().ok_or_else(|| {
                        quick_xml::Error::Io(io::Error::other("wrong YAML value"))
                    })?;
                    start_tag.push_attribute((key.get(1..).unwrap(), value));
                }
            }
            w.write_event(Event::Start(start_tag))?;
            for (k, v) in h {
                let key = k
                    .as_str()
                    .ok_or_else(|| quick_xml::Error::Io(io::Error::other("wrong YAML key")))?;
                if !key.starts_with('@') {
                    let name = &Vec::from(key);
                    create(
                        w,
                        BytesStart::borrowed_name(name),
                        BytesEnd::borrowed(name),
                        v,
                    )?;
                }
            }
            w.write_event(Event::End(end_tag))?;
        }
        _ => return Err(quick_xml::Error::Io(io::Error::other("wrong YAML type"))),
    };
    Ok(())
}

fn gen_xml(
    root: &[u8],
    attrs: &str,
    yamls: Vec<yaml_rust::yaml::Yaml>,
) -> std::result::Result<Vec<u8>, quick_xml::Error> {
    let mut writer = quick_xml::Writer::new(io::Cursor::new(Vec::new()));

    let mut root_start = BytesStart::borrowed_name(root);
    let re = regex::Regex::new(r#"([\w:-]+)="([\w:/\.-]+)""#).unwrap();
    for attr in re.captures_iter(attrs) {
        root_start.push_attribute((&attr[1], &attr[2]))
    }

    if yamls.is_empty() {
        writer.write_event(Event::Empty(root_start))?;
    } else {
        for yaml in yamls {
            create(
                &mut writer,
                root_start.clone(),
                BytesEnd::borrowed(root),
                &yaml,
            )?;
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
    let matches = clap::App::new("yaml2xml")
        .arg(
            clap::Arg::with_name("INPUT")
                .help("Sets the input file to use")
                .required(true)
                .index(1),
        )
        .arg(
            clap::Arg::with_name("root")
                .help("root tag")
                .long("root")
                .takes_value(true),
        )
        .arg(
            clap::Arg::with_name("attrs")
                .help("attributes for root tag e.g. namespace")
                .long("attrs")
                .takes_value(true),
        )
        .get_matches();

    process::exit(match read_file(matches.value_of("INPUT").unwrap()) {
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
                let root = matches.value_of("root").unwrap_or("root");
                match gen_xml(
                    root.as_bytes(),
                    matches.value_of("attrs").unwrap_or(""),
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
