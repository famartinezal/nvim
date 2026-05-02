// Test Rust file for hover functionality
// Position cursor on words like 'Vec', 'String', 'println!', 'Result' and press K

use std::collections::HashMap;

fn main() {
    // Test hover on these Rust types and functions:
    let mut vector = Vec::new();  // hover on 'Vec'
    vector.push(1);
    vector.push(2);
    
    let text = String::from("Hello, world!");  // hover on 'String'
    println!("Text: {}", text);  // hover on 'println!'
    
    let mut map = HashMap::new();  // hover on 'HashMap'
    map.insert("key", "value");
    
    match process_data(&text) {  // hover on 'match'
        Ok(result) => println!("Success: {}", result),  // hover on 'Ok'
        Err(e) => println!("Error: {}", e),  // hover on 'Err'
    }
}

fn process_data(input: &str) -> Result<String, String> {  // hover on 'Result'
    if input.is_empty() {
        Err("Input is empty".to_string())  // hover on 'to_string'
    } else {
        Ok(input.to_uppercase())  // hover on 'to_uppercase'
    }
}