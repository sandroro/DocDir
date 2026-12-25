# Mermaid Image

See [doc/examples/WorkingDir/4_Fig/Mermaid](https://github.com/ESG-Elektroniksystem-und-Logistik-GmbH/DocDir/blob/main/doc/examples/WorkingDir/4_Fig/Mermaid).

The diagram is checked while the document is built.
The build stops with a message for

* syntax errors, with the line of the diagram,
* formulas (`$$x^2$$`), Mermaid can only display them with HTML, which is not supported in the PDF,
* other content which needs HTML.

The texts use the font DejaVu Sans.
Settings of a diagram, e.g. its theme, are given in the diagram as described in the [documentation of Mermaid](https://mermaid.js.org/config/configuration.html).
HTML labels can not be enabled.
