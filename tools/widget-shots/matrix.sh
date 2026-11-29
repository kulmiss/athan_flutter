#!/bin/bash
# usage: ./matrix.sh "en dark 1.0" "ar light 2.0" ...   (needs JAVA_HOME = JDK 17)
cd "$(dirname "$0")"
for c in "$@"; do set -- $c
  ./gradlew --console=plain -Dshots.locale=$1 -Dshots.theme=$2 -Dshots.fontScale=$3 recordPaparazziDebug > build-$1-$2-$3.log 2>&1
  r=$(grep -oE 'BUILD [A-Z]+' build-$1-$2-$3.log); n=$(grep -c . build/w2-problems-$1-$2-$3.txt 2>/dev/null)
  python3 crop.py
  echo "$c: ${r:-TIMEOUT} problems=${n:-0}"
done
