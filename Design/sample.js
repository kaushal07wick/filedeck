// Fictional, in-memory data. Sizes are in KB. A reload restores the snapshot.
const entries = []
const kinds = {
  pdf: 'PDFs',
  png: 'Images',
  jpg: 'Images',
  zip: 'Archives',
  dmg: 'Installers',
  mp3: 'Audio',
  mov: 'Videos',
  swift: 'Code',
  js: 'Code',
  app: 'Applications',
  url: 'Links'
}

function file(name, kb = 0, text = '', palette = '') {
  const id = entries.length
  const ext = name.split('.').pop().toLowerCase()
  const item = { id, name, ext, kb, text, palette, kind: kinds[ext] || 'Documents', day: 20 - ((id * 7) % 19) }
  entries.push(item)
  return item
}

function folder(name, items = []) {
  const dir = Object.assign(file(name), { items, kind: 'Folders' })
  for (const item of items) item.parent = dir
  return dir
}

const alpine = folder('Alpine Archive', [
  file('Summit.jpg', 3450, 'First light at the pass', 'ice'),
  file('Route notes.md', 2, 'Day one\nFollow the ridge from the lake. Meet at the north gate before sunrise.'),
  file('Trail map.pdf', 326, 'Alpine trail guide\nNorth loop    8.4 km\nWest ridge    4.2 km')
])
const brand = folder('Brand Assets', [
  file('Palette.png', 412, 'Dawn palette', 'sunset'),
  file('Identity.pdf', 5830, 'Orbit Studio\nVisual identity guidelines\nWinter edition'),
  file('Wordmarks.zip', 866, 'Six vector wordmarks and print-ready outlines.')
])
const coast = folder('Coastal Study', [
  file('Blue hour.jpg', 4250, 'Blue hour over the bay', 'sea'),
  file(
    'Contact sheet.pdf',
    820,
    'Coastal Study\nA series by North Pier Studio\n\n01    Tidal pools\n02    Blue hour\n03    Last ferry'
  )
])
const downloads = folder('Downloads', [
  alpine,
  brand,
  coast,
  folder('Design Library', [
    folder('Components', [
      file(
        'Buttons.swift',
        9,
        'import SwiftUI\n\nstruct PrimaryButton: View {\n    var body: some View {\n        Button("Save") { }\n    }\n}'
      )
    ]),
    file('Design tokens.json', 12, '{\n  "spacing": 8,\n  "radius": 12,\n  "accent": "ocean"\n}'),
    file('Release notes.md', 4, 'Updates\nAdded compact controls, keyboard shortcuts and a larger type scale.')
  ]),
  folder('Field Notes', [
    file('Observations.md', 6, 'Field notes\nThe coast turns silver just before dawn.'),
    file('Harbour.mp3', 3480, 'Water against the pier · 02:28')
  ]),
  folder('Font Collection', [
    file('Specimens.pdf', 1250, 'Aa Bb Cc\nRegular · Medium · Bold\n\n0123456789'),
    file('Typefaces.zip', 4730)
  ]),
  folder('Launch Files', [
    file('Launch plan.md', 3, 'Launch checklist\nProofread the release notes\nExport the poster\nSend invitations'),
    file('Poster.png', 2830, 'Launch poster', 'sunset')
  ]),
  folder('Motion Tests', [
    file('Orbit.mov', 38400, 'Animation study · 00:14', 'sea'),
    file('Render notes.txt', 2, 'Render at 24 frames per second.')
  ]),
  folder('Northstar v2', [
    file('Roadmap.pdf', 602, 'Northstar\nVersion 2.0\n\nPlan    Design    Build    Launch'),
    file('Layouts.zip', 8140)
  ]),
  folder('Release Builds', [
    file('Orbit.dmg', 43050),
    file('Changes.md', 12, 'Orbit 2.1\nRefined window controls and faster previews.')
  ]),
  file('Aurora.jpg', 2780, 'Aurora over the mountains', 'ice'),
  file(
    'Brand brief.pdf',
    504,
    'Brand brief\nNorth Pier Studio\n\nBuild a warm identity for the winter collection. Use hues from the harbour at dusk.'
  ),
  file(
    'Budget.csv',
    28,
    'Category,Planned,Spent\nTravel,1500,825\nEquipment,850,640\nDesign,2100,1800\nPrint,300,186'
  ),
  file('Canyon.png', 5482, 'Canyon at dusk', 'sunset'),
  file('Demo kit.zip', 19570, 'Launch graphics, sample projects and copy.'),
  file('Evening tide.mp3', 5140, 'Field recording · 03:48'),
  file('Ferry.jpg', 3720, 'Beyond the breakwater', 'sea'),
  file(
    'Getting started.md',
    7,
    'Getting started\nOpen a folder with a double click.\nPress Space to preview a selection.\nPress Return to rename it.'
  ),
  file('Harbour reel.mov', 72400, 'Behind the scenes · 00:32', 'sea'),
  file(
    'Invoice 042.pdf',
    310,
    'Invoice 042\nNorth Pier Studio\n\nArt direction    1,240\nPrint proofs          80\nTotal                1,320'
  ),
  file('Lake study.jpg', 2276, 'Still water', 'ice'),
  file('Meeting notes.txt', 4, 'Next steps\nChoose three images from the coastal study for the zine.'),
  file('Orbit Studio.dmg', 99200),
  file(
    'Prototype.swift',
    18,
    'import SwiftUI\n\nstruct Preview: View {\n    var body: some View {\n        Text("Hello, Orbit")\n    }\n}'
  ),
  file('Storyboards.zip', 8210),
  file('.project.json', 1, '{ "project": "Coastal Study" }')
])
const desktop = folder('Desktop', [
  folder('Client review', [file('Proposal.pdf', 859, 'Photography proposal\nDecember print series')]),
  file('Today.md', 2, 'Today\nReview the print proofs and confirm the colour palette.'),
  file('Wallpaper.jpg', 1850, 'Evening glow', 'sunset')
])
const documents = folder('Documents', [
  folder('Reports', [file('Annual report.pdf', 900, 'Studio overview\nAnnual report')]),
  folder('Projects', [file('Milestones.csv', 6, 'Project,Phase\nNorthstar,Review\nCoastal Study,Editing')]),
  file('Reading list.md', 3, 'Books for winter\nThe Colour of Light\nLines on Paper')
])
const pictures = folder(
  'Pictures',
  ['Daybreak', 'Highlands', 'Inlet', 'Sandstone', 'Snowfall', 'Tideline'].map((name, i) =>
    file(name + '.jpg', 1650 + 215 * i, name, ['sunset', 'ice', 'sea'][i % 3])
  )
)
const applications = folder(
  'Applications',
  ['Calendar', 'Maps', 'Music', 'Notes', 'Photos', 'Safari'].map((name) =>
    file(name + '.app', 40000, name + ' for macOS')
  )
)
const home = folder('Home', [
  desktop,
  documents,
  downloads,
  pictures,
  folder('Music', [file('Morning mix.mp3', 6105, 'Studio mix · 04:12')])
])
const disk = folder('Macintosh HD', [applications, home])
const cloud = folder('iCloud Drive', [
  folder('Shared', [file('Feedback.md', 3, 'Approved for print.')]),
  file('Travel plans.pdf', 640, 'Ferry schedule\nSaturday 08:30')
])
const shelf = folder('Shelf')
const bookmarks = folder('Bookmarks', [
  file('FreeUI Folders.url', 1, 'https://freeui.frommybalcony.com/components/folders/')
])
const spaces = []
const pinned = []
shelf.items.push(brand, downloads.items[11])
const library = [
  [home, 'home'],
  [desktop, 'desktop'],
  [downloads, 'download'],
  [documents, 'doc'],
  [pictures, 'photo'],
  [applications, 'grid'],
  [shelf, 'tray'],
  [bookmarks, 'bookmark']
]
