// A visitor from outside whose browser reads French or Chinese gets that page. A link within the site is left alone.
const wanted = navigator.languages.map((l) => l.slice(0, 2)).find((l) => ['en', 'fr', 'zh'].includes(l))
if (document.documentElement.lang === 'en' && wanted && wanted !== 'en' && !document.referrer.startsWith(location.origin)) {
  location.replace(`/${wanted}${location.pathname}${location.search}`)
}

// On an iPhone or iPad, which says it's a Mac, the App Store's button comes first.
if (/iPhone|iPad/.test(navigator.userAgent) || (/Mac/.test(navigator.userAgent) && navigator.maxTouchPoints > 1)) document.documentElement.classList.add('touch')

addEventListener('DOMContentLoaded', () => {
  // The update page: the Mac app opens it with its version in the address.
  const latest = document.querySelector('[data-new]'), yours = new URLSearchParams(location.search).get('v')
  if (latest && /^\d+(\.\d+)*$/.test(yours ?? '')) {
    const older = yours.localeCompare(latest.dataset.new, 'en', { numeric: true }) < 0
    latest.textContent = (older ? latest.dataset.old : latest.dataset.same).replace('{yours}', yours)
  }

  // The sample page takes words as Folio does: at the height of a line they go on its baseline, in the type of its nearest
  // text; elsewhere, where the click was, in the nearest line's.
  const sheet = document.querySelector('.sheet')
  sheet?.addEventListener('click', ({ clientX: x, clientY: y, target }) => {
    if (target.closest('[contenteditable]') || !getSelection().isCollapsed) return
    const lines = [...sheet.querySelectorAll('[data-line]')].map((line) => ({ line, box: line.getBoundingClientRect() }))
    const beside = lines.filter(({ box }) => box.top <= y && y <= box.bottom)
    const away = ({ box }) => Math.hypot(Math.max(box.left - x, 0, x - box.right), Math.max(box.top - y, 0, y - box.bottom))
    const { line, box } = (beside.length ? beside : lines).sort((a, b) => away(a) - away(b))[0]
    const style = getComputedStyle(line), height = parseFloat(style.lineHeight), top = parseFloat(style.paddingTop)
    const words = document.createElement('span')
    words.className = 'add typed'
    words.contentEditable = 'plaintext-only'
    words.spellcheck = false
    words.style.left = `${x - box.left}px`
    words.style.top = `${beside.length ? top + Math.max(0, Math.floor((y - box.top - top) / height)) * height : y - box.top - height / 2}px`
    words.style.maxWidth = `${sheet.getBoundingClientRect().right - x - 8}px`
    words.addEventListener('blur', () => { if (!words.textContent.trim()) words.remove() })
    line.append(words)
    words.focus()
  })
  sheet?.addEventListener('keydown', (e) => { if (e.key === 'Escape') document.activeElement.blur() })
})
