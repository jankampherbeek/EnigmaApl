#!/bin/zsh
# update-manual.sh
# EnigmaApl is open source. For more information see se_license.html and License, both at the root of the application.
# Created by Jan Kampherbeek 2026
#
# Run after changing the manual. The source of the manual is the help book of EnigmaApl:
#   EnigmaApl/EnigmaApl.help/Contents/Resources/<lang>.lproj/*.html  (one folder per language)
#   EnigmaApl/EnigmaApl.help/Contents/Resources/shared/               (style sheet, images)
# The script
#   1. rebuilds the search indexes of the help book (used by the search field in the Help menu), and
#   2. copies the pages to EnigmaWin/EnigmaWin/Resources/Manual/<lang>/ and .../shared/.

set -euo pipefail
root=${0:A:h:h:h}                                   # ~/Development
book=$root/EnigmaApl/EnigmaApl/EnigmaApl.help/Contents/Resources
win=$root/EnigmaWin/EnigmaWin/Resources/Manual

for lproj in $book/*.lproj; do
    lang=${${lproj:t}%.lproj}
    # -l: language of the index; -s: leave out common words (built-in lists exist for en, de and fr, not for nl).
    index_options=(-l $lang)
    [[ $lang == (en|de|fr) ]] && index_options+=(-s $lang)
    (cd $lproj && hiutil -I lsm -Ca $index_options -f EnigmaApl.helpindex . \
               && hiutil -I corespotlight -Ca $index_options -f EnigmaApl.cshelpindex .)
    mkdir -p $win/$lang
    rsync -a --delete --exclude 'EnigmaApl.*helpindex' --exclude 'InfoPlist.strings' $lproj/ $win/$lang/
    echo "updated $lang"
done
rsync -a --delete $book/shared/ $win/shared/
echo "done"
