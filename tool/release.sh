PROJECT=lltgetpos
DIR=`pwd`/..
VER=${VER:-`date +%Y%m%d.0`}

TEMP=/tmp

echo "Making Release $VER. Ctrl-C to cancel."
read REPLY
if test -d "$TEMP/$PROJECT"; then
  echo "Warning: the directory '$TEMP/$PROJECT' is found:"
  echo
  ls $TEMP/$PROJECT
  echo
  echo -n "I'm going to remove this directory. Continue? yes/No"
  echo
  read REPLY <&2
  case $REPLY in
    y*|Y*) rm -rf $TEMP/$PROJECT;;
    *) echo "Aborted."; exit 1;;
  esac
fi
echo
git commit -m "Releases $VER" --allow-empty
git archive --format=tar --prefix=$PROJECT/ HEAD | (cd $TEMP && tar xpf -)
cd $TEMP
rm -rf $PROJECT/tests $PROJECT/tool
rm -rf $PROJECT-orig
cp -r $PROJECT $PROJECT-orig
cd $PROJECT
perl -pi.bak -e "s/\\\$VER\\\$/$VER/g" README.md
rm -f README.md.bak
cd ..
diff -urN $PROJECT-orig $PROJECT
tar zpcf $DIR/$PROJECT-$VER.tar.gz $PROJECT
echo
echo You should execute
echo
echo "  git push && git tag $VER && git push origin $VER"
echo
echo Informations for submitting CTAN: 
echo "  CONTRIBUTION: lltgetpos"
echo "  SUMMARY:      \pdfsetmatrix-aware alternative of \savepos primitive"
echo "  DIRECTORY:    macros/luatex/generic/lltgetpos"
echo "  LICENSE:      mit (MIT License)"
echo "  FILE:         $DIR/$PROJECT-$VER.tar.gz"

