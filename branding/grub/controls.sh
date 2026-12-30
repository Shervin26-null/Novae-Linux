#!/usr/bin/env bash
# Produce GRUB's nine-slice controls from two small shapes. No fonts,
# rendered menu text or changes to the supplied background are involved.
set -Eeuo pipefail
out=${1:?pass the theme directory}
mkdir -p "$out"
tmp=$(mktemp -d "$out/.controls.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

# Oversample the 9px corners and the selection chevron. Only the flat
# middle 8px of each row is stretched horizontally by gfxmenu.
for style in row focus; do
    if [[ $style == focus ]]; then
        fill='#c9a5ff'
        edge='#eedaff'
        mark=(-stroke '#311557' -strokewidth 9 -draw 'polyline 189,69 213,91 189,113')
    else
        fill='#100c24db'
        edge='#9c83d550'
        mark=()
    fi
    magick -size 288x184 xc:none -fill "$fill" -stroke "$edge" -strokewidth 4 \
        -draw 'roundrectangle 2,2 285,181 35,35' -fill none "${mark[@]}" \
        -filter Box -resize '72x46!' -strip "PNG32:$tmp/$style.png"
    # Left pad 24, center 8, right pad 40. Vertical pads 9 around 28.
    for spec in nw:24x9+0+0 n:8x9+24+0 ne:40x9+32+0 \
                w:24x28+0+9 c:8x28+24+9 e:40x28+32+9 \
                sw:24x9+0+37 s:8x9+24+37 se:40x9+32+37; do
        magick "$tmp/$style.png" -crop "${spec#*:}" +repage -strip \
            "PNG32:$out/${style}_${spec%%:*}.png"
    done
done

# Darken the area immediately behind the keys, leaving the artwork intact.
magick -size 8x62 'gradient:#05031300-#050313ff' -channel A \
    -evaluate multiply 1.65 +channel -strip "PNG32:$out/footer.png"
