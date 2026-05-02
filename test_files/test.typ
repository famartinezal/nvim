#import "@preview/minimal-note:0.10.0": *
#show: style-algorithm
#set text(font: ("Ubuntu Nerd Font Propo", "Symbols Nerd Font"), size: 11pt)
#set text(lang: "es")        // idioma (afecta guionado y comillas)
#set text(region: "CO")      // opcional: región (es-CO)

#show raw: set text(font: "FiraCode Nerd Font", size: 10pt)
#show: minimal-note.with(
  title: [Documento de prueba en Typst],
  author: [Fredy Martínez],
  date: datetime.today().display("[day]-[month]-[year]")
)

= Introducción

Este es un documento de prueba de typst, muestra algunas funcionalidades básicas y avanzadas.

#figure(
  image("assets/fig-som-plot-1.png"),
  caption: [Self-Organizing Map (SOM) visualization showing cluster patterns in the analyzed dataset. Each hexagonal cell represents a neuron, with colors indicating different cluster memberships.]
) <fig-som>

= Teoría de Probabilidades

These probability laws, such as the #link(<chain-rule>, "Chain rule") are fundamental. You can learn more about the link Chain Rule in #link("https://www.youtube.com/watch?v=wl1myxrtQHQ", "this video").
Ver imagen en @fig-som.
== Chain Rule
<chain-rule>

For two events $A$ and $B$, the *Chain Rule* _otro texto_ states $ PP(A inter B) = PP(B bar A) PP(A). $
== PSRL
// TODO 
The PSRL algorithm is shown in #link(<psrl-alg>, "Algorithm 1").

#algorithm-figure(
  "Posterior Sampling for Reinforcement Learning (PSRL)",
  inset: 3.5pt,
  {
    import algorithmic: *
    [*Input:* Prior $P(cal(M) in dot)$]
  },
  {
    [*for* $k in [K]$ *do*]
  },
  {
    [#h(2%) Sample $M_k ~ PP(cal(M) in dot bar H_k)$]
  },
  {
    [#h(2%) Obtain optimal policy $pi^k = pi^*_(M_k)$]
  },
  {
    [#h(2%) Execute $pi^{(k)}$ and get trajectory $tau_k$]
  },
  {
    [#h(2%) Update history $H_{k+1} = H_k union tau_k$]
  },
  {
    [#h(2%) Induce posterior $P(cal(M) in dot bar H_{k+1})$]
  },
  {
    [*end for*]
  }
) <psrl-alg>

// TODO

Now, consider an application of the Chain Rule, mentioned in @chain-rule:

#green-box("Green Box", lorem(100))
#orange-box("Orange Box", lorem(100))
