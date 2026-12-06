// Shared style for the SLDS documents (proposal and final report).
// Report-only extras (TODO marker, figure placeholders) live in report.typ.

#let proposal(title: [], members: (), info: [], body) = {
  set page(paper: "a4", margin: (x: 1.6cm, y: 1.4cm), columns: 1)
  set text(font: "New Computer Modern", size: 12pt)
  set par(justify: true, leading: 0.6em, spacing: 1em)
  set enum(spacing: 0.45em, indent: 0.3em, body-indent: 0.4em)
  set heading(numbering: "1.1")

  show link: set text(fill: rgb("#1a4f8b"))

  show heading: it => block(above: 1em, below: 0.6em)[
    #set text(weight: "bold", size: 12pt)
    #if it.numbering != none { counter(heading).display(); h(0.5em) }
    #it.body
  ]

  align(center)[
    #text(size: 15pt)[#title]
    #v(0.2em)
    #info
  ]
  v(0.3em)

  body
}

#let need-review(body, color: purple, inline: true) = {
  let style = (
    fill: color.lighten(85%),
    stroke: 0.6pt + color.lighten(40%),
    radius: 4pt,
  )
  if inline {
    box(..style, inset: (x: 5pt, y: 0pt), outset: (y: 5pt), body)
  } else {
    block(..style, inset: 8pt, width: 100%, body)
  }
}
    // #grid(
    //   columns: (1fr, 1.5fr),
    //   column-gutter: 2em,
    //   align: horizon,
    //   grid(
    //     columns: 3,
    //     column-gutter: 0.5em,
    //     row-gutter: 0.5em,
    //     align: (right, center, left),
    //     ..members.map(a => (a.name, [-], a.id)).flatten(),
    //   ),
    //   // right side: info
    //   info,
    // )

// ============================================================================
//  report(..): compact scientific-report layout for the SLDS final report.
//  Adapted from the classic-msc-thesis template (Alejandro Cobos): same black
//  serif look, rules, captions above tables, booktabs tables and grey inline
//  code, but without the title page, front matter and chapter page breaks,
//  so the main text fits the 6-page limit.
// ============================================================================
#let report(
  title: [Report title],
  subtitle: none,
  short-title: none,     // running header text; defaults to title
  authors: (),           // array of content, e.g. ([hhh], [Teammate A])
  course: none,          // e.g. [42.510 Statistical Learning for Data Science]
  date: none,            // content or datetime
  info: none,            // if given, replaces the course/date/authors lines under the title
  abstract: none,
  keywords: none,
  bibliography: none,    // e.g. bibliography("refs.bib", ...)
  after-references: none, // e.g. the AI-use disclosure
  appendix: none,
  body,
) = {
  // ---- page: running header from page 2, centred page number ----
  set page(
    paper: "a4",
    margin: (x: 2.2cm, top: 2.3cm, bottom: 2.2cm),
    header: context {
      if here().page() > 1 {
        set text(size: 8.5pt, fill: luma(120))
        if short-title != none { short-title } else { title }
        h(1fr)
        course
        v(-0.6em)
        line(length: 100%, stroke: 0.4pt + luma(190))
      }
    },
    footer: context align(center, text(size: 9pt, fill: luma(110), counter(page).display())),
  )

  // ---- typography ----
  set text(font: "New Computer Modern", size: 11pt, lang: "en")
  set par(justify: true, leading: 0.62em, spacing: 0.9em)
  set enum(spacing: 0.45em, indent: 0.3em, body-indent: 0.4em)
  set list(spacing: 0.45em, indent: 0.3em, body-indent: 0.4em)
  show link: set text(fill: black)

  // ---- headings: black serif, thin rule under level 1, no page breaks ----
  set heading(numbering: "1.1", supplement: [Section])
  show heading.where(level: 1): it => block(above: 1.2em, below: 0.6em, sticky: true)[
    #set text(size: 12.5pt, weight: "bold")
    #if it.numbering != none { counter(heading).display(it.numbering); h(0.6em) }
    #it.body
    #v(-0.45em)
    #line(length: 100%, stroke: 0.5pt + luma(140))
  ]
  show heading.where(level: 2): it => block(above: 1em, below: 0.5em, sticky: true)[
    #set text(size: 11pt, weight: "bold")
    #if it.numbering != none { counter(heading).display(it.numbering); h(0.5em) }
    #it.body
  ]

  // ---- figures and tables: captions above tables, small captions ----
  show figure.where(kind: table): set figure.caption(position: top)
  set figure(gap: 0.5em)
  show figure.caption: set text(size: 9pt)
  show figure.caption: it => [
    #text(weight: "bold")[#it.supplement #context it.counter.display(it.numbering).]
    #it.body
  ]
  show figure: it => { it; v(0.2em) }

  // booktabs: heavy rule above, light rule under the header, heavy rule below
  set table(
    stroke: (x, y) => (
      top: if y == 0 { 0.9pt + black } else { none },
      bottom: if y == 0 { 0.5pt + black } else { none },
    ),
    inset: (x: 5pt, y: 3.5pt),
  )
  show table: it => block(stroke: (bottom: 0.9pt + black), it)
  show table: set text(size: 9pt)
  show table.cell.where(y: 0): set text(weight: "bold")

  // ---- block quotes (used for the research question) ----
  show quote.where(block: true): it => block(
    inset: (left: 1em, y: 0.3em),
    stroke: (left: 2pt + luma(180)),
    text(style: "italic", it.body),
  )

  // ---- code ----
  show raw.where(block: false): it => box(
    fill: luma(244), outset: (y: 2pt, x: 1pt), radius: 2pt, text(size: 0.95em, it),
  )
  show raw.where(block: true): it => block(
    fill: luma(244), inset: 8pt, radius: 3pt, width: 100%, text(size: 9pt, it),
  )

  // ---- title block (no separate title page) ----
  {
    set align(center)
    set par(justify: false)
    line(length: 100%, stroke: 0.8pt)
    v(0.2em)
    text(size: 16pt, weight: "bold", title)
    if subtitle != none { linebreak(); v(0.1em); text(size: 12pt, style: "italic", subtitle) }
    v(0.2em)
    line(length: 100%, stroke: 0.8pt)
    v(0.3em)
    if info != none {
      text(size: 10.5pt, info)
    } else {
      {
        set text(size: 9.5pt, fill: luma(80))
        let d = if type(date) == datetime { date.display("[day] [month repr:long] [year]") } else { date }
        (course, d).filter(x => x != none).join([ · ])
      }
      if authors.len() > 0 { text(size: 11pt, authors.join([ #h(0.4em)·#h(0.4em) ])); linebreak() }
    }
  }

  // ---- abstract ----
  if abstract != none {
    v(0.4em)
    block(inset: (x: 1.5em))[
      #set text(size: 10pt)
      #set par(spacing: 0.6em)
      #text(weight: "bold")[Abstract.] #abstract
      #if keywords != none [
        #v(0.2em)
        #text(weight: "bold")[Keywords:] #keywords
      ]
    ]
    v(0.2em)
  }

  body

  // ---- back matter: references, then appendix on a new page ----
  if bibliography != none or after-references != none {
    pagebreak(weak: true)
    set heading(numbering: none)
    bibliography
    after-references
  }
  if appendix != none {
    pagebreak(weak: true)
    counter(heading).update(0)
    set heading(numbering: "A.1", supplement: [Appendix])
    appendix
  }
}
