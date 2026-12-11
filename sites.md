# Sites tracked in Umami

One row per website. Grab the `data-website-id` from **Settings → Websites** in
the Umami dashboard (or from the tracking snippet it gives you) and paste it in.

| Site | Domain | `data-website-id` |
| --- | --- | --- |
| Blur | blur.satyyam.me | `27405605-0c3b-4882-96ef-5de62558a66f` |
| Boombox | boombox.satyyam.me | `538681f9-4f2a-40ad-9ed5-44726bbbfed2` |
| Portfolio | www.satyyam.me | `9f3900fb-320d-4e6e-8a89-dd45e212bc25` |
|  |  |  |

Paste this snippet just before `</head>` on each site (change only the id):

```html
<script defer src="https://stats.satyyam.me/script.js" data-website-id="YOUR-ID"></script>
```
