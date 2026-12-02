// Imports and helpers shared by the sections of the deck
#import "@preview/touying:0.8.0": *
#import "@preview/fletcher:0.5.8" as fletcher: diagram, edge, node
#import "theme.typ": *

#let repo = "https://github.com/mineichen/imbuf"

// One memory cell of the layout diagrams
#let cell(color, label) = box(
  width: 1.45em,
  height: 1.45em,
  radius: 4pt,
  fill: color.lighten(70%),
  stroke: 0.8pt + color,
  align(center + horizon, text(size: 0.75em, weight: "semibold", fill: color.darken(40%), label)),
)
#let c0 = palette.accent
#let c1 = palette.cyan
#let c2 = palette.warm

// Nodes of the diagrams
#let typed-node(pos, body, name) = node(pos, body, name: name, fill: palette.accent.lighten(88%), stroke: 0.8pt + palette.accent)
#let dynamic-node(pos, body, name) = node(pos, body, name: name, fill: palette.cyan.lighten(88%), stroke: 0.8pt + palette.cyan)
