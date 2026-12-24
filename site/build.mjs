// Makes Folio's website, folio.alpha-pms.com, into dist/: the pages below in each language, and what's in public/ as it is.
// `node site/build.mjs`. The version on it is the Mac app's, from Info.plist.
import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import en from './words/en.mjs'
import fr from './words/fr.mjs'
import zh from './words/zh.mjs'

const here = import.meta.dirname, dist = `${here}/dist`, site = 'https://folio.alpha-pms.com', github = 'https://github.com/Josephhamze/folio'
const dmg = `${github}/releases/latest/download/Folio.dmg`, store = 'https://apps.apple.com/app/id6830885527'
const version = /CFBundleShortVersionString<\/key>\s*<string>([\d.]+)/.exec(readFileSync(`${here}/../Info.plist`, 'utf8'))[1]
const languages = { en: ['', en], fr: ['/fr', fr], zh: ['/zh', zh] }

/** Every language says as much as English does, in the same order. */
function same(a, b, at) {
  if (typeof a !== typeof b || (a && typeof a === 'object' && String(Object.keys(a)) !== String(Object.keys(b)))) throw Error(`The words differ from English at ${at}`)
  if (a && typeof a === 'object') for (const k in a) same(a[k], b[k], `${at}.${k}`)
}
same(en, fr, 'fr')
same(en, zh, 'zh')

const arrow = '<svg class="i" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12h14M12 5l7 7-7 7"/></svg>'
const plus = '<svg class="i" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12h14M12 5v14"/></svg>'

const get = (w) => `<div class="get"><a class="btn mac" href="${dmg}">${w.mac}${arrow}</a><a class="btn ios" href="${store}">${w.ios}${arrow}</a></div>`
const news = (w) => [w.news.all, w.news.mac].map(([where, what]) => `<h3>${where}</h3><ul>${what.map((x) => `<li>${x}</li>`).join('')}</ul>`).join('')

/** A picture of Folio by day and by night. One that isn't shown is never fetched. */
const picture = (l, name, [w, h], alt) => `<picture><source media="(prefers-color-scheme: dark)" srcset="/p/${name}-${l}-dark.avif"><img src="/p/${name}-${l}-light.avif" width="${w}" height="${h}" alt="${alt}" loading="lazy"></picture>`

const added = (x) => `<span class="add">${x}</span>`
const sheet = (l, s) => `<article class="sheet" aria-label="${s.about}">
<p class="s1" data-line>${s.title}</p><p class="s2" data-line>${s.sub}</p><p class="s3" data-line>${s.ref}</p><hr>
<p data-line>${s.intro}</p>
<div class="fields">${s.fields.map(([k, v]) => `<p><span data-line>${k}</span><span>${v ? added(v) : `<span class="add" contenteditable="plaintext-only" spellcheck="false" role="textbox" aria-label="${k}" data-here="${s.here}"></span>`}</span></p>`).join('')}</div>
${s.rules.map((r) => `<p class="rule" data-line>${r}</p>`).join('')}
<table>${s.sums.map(([k, v]) => `<tr><td data-line>${k}<td data-line>${v}`).join('')}<tr><th data-line>${s.total[0]} ${added(s.total[1])}<th data-line>${s.total[2]}</table>
<div class="fields foot"><p><span data-line>${s.signed[0]}</span><span><img class="add" src="/p/sign-${l}.svg" alt="${s.signed[1]}"></span></p><p><span data-line>${s.date[0]}</span><span>${added(s.date[1])}</span></p><img class="add stamp" src="/p/stamp-${l}.webp" width="288" height="288" alt="${s.stamp}"></div>
</article>`

const home = (l, w, at, h = w.home) => `
<section class="hero in">
  <div>
    <h1>${h.h1.split('|').map((line) => `<span><span>${line}</span></span>`).join(' ')}</h1>
    <p class="lead">${h.lead}</p>
    ${get(w)}
    <p class="small">${w.needsMac}${w.needsIos}${w.stores}</p>
  </div>
  <div class="try">
    <div class="bar"><span>${h.hint}</span><label>${h.show}<input type="checkbox" role="switch" checked></label></div>
    ${sheet(l, h.sheet)}
  </div>
</section>
<section class="in">
  <div class="words"><h2>${h.window[0]}</h2><p>${h.window[1]}</p></div>
  <div class="window wide">${picture(l, 'window', [1000, 850], h.window[2])}</div>
  <div class="phone narrow">${picture(l, 'phone', [402, 874], h.window[2])}</div>
</section>
<section class="in two">
  <div class="words"><h2>${h.sign[0]}</h2><p>${h.sign[1]}</p><h3>${h.stamp[0]}</h3><p>${h.stamp[1]}</p></div>
  <div class="phone">${picture(l, 'pad', [402, 874], h.sign[2])}</div>
</section>
<section class="in two redact">
  <div class="words"><h2>${h.scan[0]}</h2><p>${h.scan[1]}</p></div>
  <div class="words"><h2>${h.redact[0]}</h2><p>${h.redact[1]}</p>
    <p class="strip">${h.redact[2].join(`<span class="gone" role="img" aria-label="${h.redact[4]}"></span>`)}</p><p class="small">${h.redact[3]}</p></div>
</section>
<section class="in two pages">
  <div class="tablet">${picture(l, 'pages', [1032, 1376], h.pages[2])}</div>
  <div class="words"><h2>${h.pages[0]}</h2><p>${h.pages[1]}</p><dl>${h.jobs.map(([k, v]) => `<dt>${k}</dt><dd>${v}</dd>`).join('')}</dl></div>
</section>
<section class="night"><div class="in">
  <div class="words"><h2>${h.read[0]}</h2><p>${h.read[1]}</p></div>
  <div class="window"><img src="/p/night-${l}.avif" width="1000" height="700" alt="${h.read[2]}" loading="lazy"></div>
</div></section>
<section class="in words offline"><h2>${h.offline[0]}</h2><p>${h.offline[1]}</p><p><a href="${github}">${h.offline[2]}</a> <a href="${at}/privacy">${w.privacy}</a></p></section>
<section class="in side"><h2>${w.news.title}</h2><div class="news">${news(w)}</div></section>
<section class="in side" id="get"><div><h2>${h.get[0]}</h2><p>${h.get[1]}</p></div>
  <div class="gets"><div><h3>Mac</h3><p>${w.needsMac}${h.get[2]}</p><a class="btn mac" href="${dmg}">${w.mac}${arrow}</a></div>
  <div><h3>iPhone, iPad</h3><p>${w.needsIos}${w.stores}</p><a class="btn ios" href="${store}">App Store${arrow}</a></div></div>
</section>`

const support = (w, h = w.help) => `
<div class="in read"><h1>${h.title}</h1><p class="lead">${h.lead}</p>
${h.groups.map(([name, all]) => `<h2>${name}</h2><div class="faq">${all.map(([q, ...a]) => `<details><summary>${q}${plus}</summary>${a.map((x) => `<p>${x}</p>`).join('')}</details>`).join('')}</div>`).join('\n')}
<h2>${h.keys[0]}</h2><p>${h.keys[2]}</p><ul class="keys">${h.keys[1].map(([k, v]) => `<li><kbd>${k}</kbd> ${v}</li>`).join('')}</ul></div>`

const privacy = (w, p = w.policy) => `
<div class="in read"><h1>${p.title}</h1><p class="lead">${p.says}</p>${p.parts.map(([k, v]) => `<h2>${k}</h2><p>${v}</p>`).join('')}<p>${p.ask}</p><p class="small">${p.date}</p></div>`

/** Which of the three it says is up to site.js, which knows the version in the address. */
const update = (w, u = w.update) => `
<div class="in read"><h1 data-new="${version}" data-same="${u.same}" data-old="${u.old}">${u.latest}</h1><p class="lead">${u.how}</p>${get(w)}<h2>${w.news.title}</h2><div class="news">${news(w)}</div></div>`.replaceAll('{new}', version)

const missing = (w, at) => `<div class="in read"><h1>${w.missing}</h1><p class="lead"><a href="${at}/">${w.back}</a></p></div>`

const page = (l, path, title, says, body) => {
  const [at, w] = languages[l], to = (x) => `${languages[x][0]}${path}`
  return `<!doctype html>
<html lang="${l === 'zh' ? 'zh-Hans' : l}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title}</title>
<meta name="description" content="${says}">
<link rel="canonical" href="${site}${to(l)}">
${Object.keys(languages).map((x) => `<link rel="alternate" hreflang="${x === 'zh' ? 'zh-Hans' : x}" href="${site}${to(x)}">`).join('\n')}
<link rel="alternate" hreflang="x-default" href="${site}${to('en')}">
<meta property="og:title" content="${title}">
<meta property="og:description" content="${says}">
<meta property="og:image" content="${site}/p/share-${l}.jpg">
<meta name="twitter:card" content="summary_large_image">
<meta name="apple-itunes-app" content="app-id=6830885527">
<meta name="theme-color" content="#f8fafc" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#09090b" media="(prefers-color-scheme: dark)">
<link rel="icon" href="/p/icon.png">
<link rel="apple-touch-icon" href="/p/icon-180.png">
<link rel="stylesheet" href="/site.css">
<script src="/site.js"></script>
</head>
<body>
<header class="in">
  <a class="brand" href="${at}/"><img src="/p/icon.png" width="32" height="32" alt="">Folio</a>
  <nav><a href="${at}/support">${w.support}</a><a href="${github}">${w.code}</a></nav>
  <nav class="langs" aria-label="${w.languages}">${Object.keys(languages).map((x) => `<a href="${to(x)}" lang="${x === 'zh' ? 'zh-Hans' : x}"${x === l ? ' aria-current="true"' : ''}>${languages[x][1].name}</a>`).join('')}</nav>
</header>
<main>${body}
</main>
<footer class="in"><span>Folio ${version}</span><a href="${at}/support">${w.support}</a><a href="${at}/privacy">${w.privacy}</a><a href="${github}">${w.code}</a><span>${w.licence}</span></footer>
</body>
</html>
`
}

rmSync(dist, { recursive: true, force: true })
cpSync(`${here}/public`, dist, { recursive: true })
for (const [l, [at, w]] of Object.entries(languages)) {
  mkdirSync(`${dist}${at}`, { recursive: true })
  const write = (file, path, title, says, body) => writeFileSync(`${dist}${at}/${file}.html`, page(l, path, title, says, body))
  write('index', '/', w.home.title, w.home.says, home(l, w, at))
  write('support', '/support', w.help.title, w.help.says, support(w))
  write('privacy', '/privacy', `Folio: ${w.policy.title}`, w.policy.says, privacy(w))
  write('update', '/update', w.update.title, w.update.says, update(w))
  write('404', '/', 'Folio', w.missing, missing(w, at))
}
console.log(`Folio ${version}'s site is in ${dist}`)
