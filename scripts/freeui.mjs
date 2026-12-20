// Render FreeUI's published CSS layers once. FileDeck composes them with native text and motion.
import { webkit } from "playwright"
import { resolve } from "node:path"
import { pathToFileURL } from "node:url"

const root = resolve(process.argv[2])
const out = "Sources/FileDeck/Artwork"
const browser = await webkit.launch({ headless: true })
try {
  const page = await browser.newPage({ viewport: { width: 400, height: 400 }, deviceScaleFactor: 3 })
  await page.route(/^https?:/, route => route.abort())
  async function open(name) {
    await page.goto(pathToFileURL(resolve(root, name + ".html")).href)
    await page.evaluate(() => document.fonts.ready)
  }
  async function capture(name, container, css) {
    const style = await page.addStyleTag({ content: css })
    await page.locator(container).screenshot({
      path: out + "/" + name + ".png", omitBackground: true, animations: "disabled"
    })
    await style.evaluate(node => node.remove())
  }

  await open("material-texture")
  const card = ".clean-folder-card"
  await capture("TextureBack", card, card + "__files," + card + "__face { visibility:hidden }")
  await capture("TexturePocket", card, card + "__back," + card + "__files," + card + "__face > * { visibility:hidden }")
  await capture("TexturePaper", card + "__file:first-child",
    card + "__back," + card + "__face," + card + "__file:not(:first-child) { visibility:hidden }")

  await open("glass")
  await page.addStyleTag({ content: 'body.glass-preview{background:transparent}.glass-folder{font-size:2px}.folder-label{display:none}' })
  for (const [name, visible] of [
    ["Glass", "*"], ["GlassBack", ".folder-back,.folder-tab"],
    ["GlassPage", ".sheet-back"], ["GlassPaper", ".sheet-front"]
  ]) {
    await capture(name, ".glass-folder", ".folder-icon > span:not(:is(" + visible + ")) {visibility:hidden}")
  }

  // A transparent screenshot loses the backdrop. Bake FreeUI's blur into the moving cover.
  await page.evaluate(() => {
    const icon = document.querySelector(".folder-icon")
    const cover = icon.querySelector(".folder-cover")
    const backdrop = icon.cloneNode(true)
    backdrop.querySelector(".folder-cover").remove()
    backdrop.style.filter = getComputedStyle(cover).backdropFilter
    cover.append(backdrop)
  })
  await capture("GlassCover", ".glass-folder", `
    .glass-folder > .folder-icon > span:not(.folder-cover) { visibility:hidden }
    .folder-cover { overflow:hidden; -webkit-backdrop-filter:none; backdrop-filter:none }
    .folder-cover > .folder-icon {
      inset:-37em auto auto -7em; width:104em; height:104em;
      background:#f5f5f5; box-shadow:0 0 0 40em #f5f5f5; transform:none; perspective:none
    }
    .folder-cover::before {
      content:""; position:absolute; inset:-1em; z-index:1;
      border:inherit; border-radius:inherit; background:inherit; box-shadow:inherit
    }
  `)
} finally {
  await browser.close()
}
