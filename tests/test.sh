#! /bin/bash

# test.sh <basename>
basename=$1
lualatex $1 && lualatex $1 && mv $1.log $1_pdf.log && mv $1.pdf $1_pdf.pdf
dvilualatex "\def\DRV{xdvipsk}\input $1" && dvilualatex "\def\DRV{xdvipsk}\input $1" && \
xdvipsk $1 && ps2pdf $1.ps $1_xdvipsk.pdf && mv $1.dvi $1_xdvipsk.dvi
dvilualatex "\def\DRV{dvipdfmx}\input $1" && dvilualatex "\def\DRV{dvipdfmx}\input $1" && \
mv $1.log $1_dvipdfmx.log && dvipdfmx $1 -o $1_dvipdfmx.pdf && mv $1.dvi $1_dvipdfmx.dvi
ls -l $1_*.pdf
rm *.aux *.out *.ps
