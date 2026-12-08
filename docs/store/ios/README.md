# App Store creative assets (header and search results)

Sources (vector) and upload-ready PNGs for the two optional App Store
creative assets. Specs and where to upload:
[`../app-store-listing.md`](../app-store-listing.md#product-page-header-and-search-results-assets).

| File | Asset | Size |
|---|---|---|
| `app-store-header.svg` → `product-page-header-3840x1646.png` | Product Page Header | 3840 × 1646 (21:9) |
| `app-store-search-results.svg` → `search-results-3840x2560.png` | Search Results (max size, upload this one) | 3840 × 2560 (3:2) |
| `app-store-search-results.svg` → `search-results-1920x1280.png` | Search Results (min size, spare) | 1920 × 1280 (3:2) |

All PNGs are RGB with no alpha channel (Apple: "Images can't include alpha
channels or transparencies"). The same files are in
`~/Documents/perseveo-screenshots/store/ios/app-store-header/`.

## Re-rendering

The SVGs use Fredoka 600 and Nunito 600 from Google Fonts, so render them in
Chrome, not with rsvg-convert. Use a small HTML page (kept outside the repo)
that links
`https://fonts.googleapis.com/css2?family=Fredoka:wght@600&family=Nunito:wght@600&display=block`,
inlines the SVG with `width`/`height` set to the output size, and has
`margin:0`. Then run:

```
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
  --hide-scrollbars --force-device-scale-factor=1 --allow-file-access-from-files \
  --virtual-time-budget=10000 --window-size=3840,1646 \
  --screenshot=product-page-header-3840x1646.png "file:///…/render.html?…"
```

Check each file with `sips -g pixelWidth -g pixelHeight -g hasAlpha <file>`
(expect `hasAlpha: no`). Check that the mark, the name and the tagline stay
inside the safe area. For the header:
`sips -c 661 1646 --cropOffset 493 1097 <file> --out safe.png`. For the
3840 search asset: `sips -c 1030 2168 --cropOffset 765 836`.
