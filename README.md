# The lltgetpos package $VER$
 * Author: Hironori Kitagawa
 * License: MIT license (See [LICENSE](LICENSE))
 * Repository: https://github.com/h-kitagawa/lltgetpos/
 * Issues: https://github.com/h-kitagawa/lltgetpos/issues
 * Requirements: plain LuaTeX / LuaLaTeX 
 
LuaTeX has `\savepos`, `\lastxpos` and `\lastypos` primitives for obtaining the absolute position on the media<sup>[[1]](#TP1)</sup>.
Although these primitives are very useful, they don't take into account primitives<sup>[[2]](#TP2)</sup> which manipulate transformation matrices in a PDF.

The `lltgetpos` package solves the problem above. This package provides the following:
 * `\lltgpsavepos`, `\lltgplastxpos`, `\lltgplastypos`: alternatives for LuaTeX primitives
 * `lltgetpos.get{pos|hpos|vpos}()`: alternatives of `pdf.get{pos|hpos|vpos}()` functions

Furthermore, this package provides "DVI version" of transformation primitives.
In PDF mode, they are just synonyms for `\pdfextension save` and so on:
 * `\lltgpsave`, `\lltgprestore`, `\lltgpsetmatrix`


## Installation

Just copy `lltgetpos.sty` and `lltgetpos.lua` to your local TeX tree: `$TEXMF/tex/luatex/lltgetpos/`.

## Basic usage

 * In PDF mode, loading `lltgetpos.sty` by `\usepackage` (LuaLaTeX) or `\input` (plain LuaTeX) suffices.
 * In DVI mode, the `<driver>` specification is needed. 
    * This is done with`\usepackage[<driver>]{lltgetpos}` in LuaLaTeX, and `\def\lltgpdriver{<driver>}\input lltgetpos.sty` in plain LuaTeX.
    * Supported `<driver>`: `dvipdfmx` and `xdvipsk`.
	* If `<driver>` is not specified, `xdvipsk` will be used.

## Documentation and references
For more detailed documentation and example, see [lltgetpos-doc.pdf](lltgetpos-doc.pdf).

There is an article for this package (in Japanese): [lltgetposパッケージについて](https://qiita.com/h-kitagawa/items/0411098986d6fb35872e).

## Notes
<a name="PT1">[1]</a>: These primitives are originally implemented in pdfTeX, under the name `\pdfsavepos`, `\pdflastxpos` and `\pdflastypos`.

<a name="PT2">[2]</a>: `\pdfextension save` (`\pdfsave` in pdfTeX), `\pdfextension restore` (`\pdfrestore` in pdfTeX) and `\pdfextension setmatrix` (`\pdfsetmatrix` in pdfTeX).
