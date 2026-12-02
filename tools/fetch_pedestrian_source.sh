#!/usr/bin/env bash
set -euo pipefail

target="${1:?Provide a directory for the pinned MakeHuman source files}"
revision=a8bc2d54ff0ac92e78ff71431b1023eda42bf482
base="https://raw.githubusercontent.com/makehumancommunity/makehuman/$revision/makehuman/data"
mkdir -p "$target"
cd "$target"
for path in 3dobjs/base.obj rigs/default.mhskel rigs/default_weights.mhw \
  targets/macrodetails/african-male-young.target; do
  curl -fsSL --retry 2 "$base/$path" -o "${path##*/}"
done
sha256sum --check <<'SUMS'
8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c  base.obj
99f179bce0aa850b45d4191a1d0d234c5851f881c057439470ded3bddf729a24  default.mhskel
0f3641d651ae3d00ad6b4ccee43142edb109d3bd909d27d9e4139ef1beed8625  default_weights.mhw
894abc1fbb3d28543a51fef16f89d5d4bdf9aa2e1534413339811a3d47818b7d  african-male-young.target
SUMS
