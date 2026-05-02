// Typst Citation Testing Demo

#set document(title: "Citation Test Document", author: "Test Author")
#set page(numbering: "1")

= Introduction
This is a test document for the Typst citation system.

== Testing Citation Insertion
// Place cursor after this text and press <leader>ty to insert citation:
//
\#raw(lang: "python")[
\# import numpy as np
]
== Testing Citation Commands  
These should be highlighted with enhanced syntax:
- Citation: #cite("smith2023")
- Multiple citations: #cite("smith2023", "jones2022")
- Reference: #ref(<fig-example>)
- Label: #label("sec-methods") <sec-methods>
- Cross-reference: @fig-example

== Test TODO Comments
// TODO: This should be searchable with <leader>st
// FIXME: This should also be found
// NOTE: Important research note

== Test Bibliography Access
Press `<leader>qb` to open the bibliography file.

== Test Text Objects
Place cursor on citation key and try:
- `vic` to select inner citation
- `gb` to go to bibliography entry

== Example References
Here are some example citations that should be highlighted:
- #cite("smith2023")
- @fig-results
- @tbl-data 
- @eq-formula

#bibliography("bibliography.bib")
