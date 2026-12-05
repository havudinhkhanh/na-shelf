#!/bin/zsh
# xem thử tranh nền bằng đúng code vẽ của app (chạy trên Mac)
cd "$(dirname "$0")/../.."
swiftc -O -o /tmp/na-preview NaShelf/Engine/Geometry.swift NaShelf/Engine/Sheets.swift NaShelf/Engine/CatPlayer.swift NaShelf/Scene/Art.swift tools/preview/main.swift 2>&1 | grep -E "error" ; /tmp/na-preview "$PWD"
