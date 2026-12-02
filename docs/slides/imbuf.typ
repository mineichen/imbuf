// imbuf overview. Build with `nix run .#slides`, present with `nix run .#present`
// Each section (`= ...`) lives in its own file in sections/
#import "common.typ": *

#show: imbuf-theme.with(
  config-info(
    title: [imbuf],
    subtitle: [Storage independent image buffers for Rust],
    author: [Markus Ineichen],
    date: datetime.today(),
  ),
)

#title-slide[
  #link(repo)[github.com/mineichen/imbuf] #sym.dot.c #link("imbuf.pdf")[PDF]
]

#include "sections/01-motivation.typ"
#include "sections/02-data-model.typ"
#include "sections/03-ecosystem.typ"
#include "sections/04-advanced-patterns.typ"

#focus-slide[
  Questions?
  #v(0.2em)
  #text(size: 0.4em, weight: "regular", link(repo)[github.com/mineichen/imbuf])
]
