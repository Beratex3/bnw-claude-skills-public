# Yuno Editor — Tam API (CoreGui `YunoEditor` / `YunoEditorBridge`)

Kaynak: `%USERPROFILE%\AppData\Local\Roblox\Plugins\YunoEditor.rbxm` kopyasından çıkarıldı (2026-11-26).
Dosya yolları `src\YunoEditor\...` altındaki dökümlere göredir (`<Ad>.<ClassName>.luau`).

## Erişim

```lua
local Y = require(game:GetService("CoreGui"):WaitForChild("YunoEditor"))   -- istemci ModuleScript
Y.stairs({ ... })                                                            -- = Bridge:Invoke("stairs", ...)
game:GetService("CoreGui").YunoEditorBridge:Invoke("stairs", { ... })      -- ham biçim
```

* `Api.serve()` (`Core/Build/Api.ModuleScript.luau:412`) plugin yüklenince `CoreGui.YunoEditorBridge` (BindableFunction) ve
  `CoreGui.YunoEditor` (ModuleScript) oluşturur; ikisi de `Archivable = false`. Ayrıca `_G.YunoEditor = Api` (yalnızca aynı Lua state).
* Dağıtım (`Api.ModuleScript.luau:422`): `OnInvoke(name, ...)` → `assert(canServe(name))` → `Api[name](...)`.
  `canServe` = `Api` üzerindeki **her fonksiyon**, `serve` / `unserve` / `setParticleCore` hariç. Yani yeni fonksiyon için
  `Api.foo = function` eklemek yeterli; ayrı bir kayıt tablosu yok.
* İstemci modülü `__index` ile her anahtarı fonksiyona çevirir: `Y.VERSION`, `Y.FUNCTIONS` **değer döndürmez**, Invoke'a gider
  ve "unknown function" hatası verir. Sürüm için `Y.ping()`.
* Bilinmeyen isim → hata: `"Yuno Editor: unknown function <ad>\n" .. help()`.
* `targets`: `nil` = Studio Selection, tek Instance veya liste (listedeki Instance olmayan öğeler sessizce atlanır;
  başka tip → `"expected an Instance or a list of Instances, got <tip>"`).
* "parts(targets)" = listedeki BasePart'lar + model/klasör içindeki tüm BasePart'lar (Terrain hariç, tekrarsız).
* "roots" = en üstteki PVInstance'lar (başka listelenen öğenin içindeki atılır; Workspace/Terrain hariç).
* Seçenekler Bindable'dan geçer: fonksiyon, karışık anahtarlı tablo geçmez.

### Undo (ChangeHistory) davranışı
`Util.record(name, fn, ...)` (`Core/Build/Util.ModuleScript.luau:62`): `TryBeginRecording("Yuno: "..name)` → `pcall(fn)` →
başarılıysa `Commit`, hata varsa `Cancel` (değişiklikler geri alınır) ve hata `error(msg, 0)` ile çağırana fırlatılır.
Zaten açık bir kayıt varsa `TryBeginRecording` nil döner ve fn düz çalışır (iç içe güvenli).
Aşağıdaki tabloda **Undo** sütunu: `R "<ad>"` = tek undo adımı `Yuno: <ad>`; `—` = kayıt yok (salt okunur ya da veri değiştirmez).

## Fonksiyonlar (45 adet köprüden çağrılabilir)

### Building (Ops)
| Fonksiyon | Parametreler | Dönüş | Undo | Notlar / hatalar |
|---|---|---|---|---|
| `move(targets, offset, space?)` | `offset: Vector3`; `space: "world"` (vars.) \| `"local"` | roots `{PVInstance}` | R "Move" | `PivotTo(pivot + delta)` |
| `rotate(targets, axis, degrees, pivot?, space?)` | `axis: "X"\|"-Y"\|Vector3\|Enum.Axis\|Enum.NormalId`; `pivot: Vector3?` (vars. seçimin sınır kutusu merkezi); `space` "world"/"local" | roots | R "Rotate" | |
| `resize(targets, face, delta, both?)` | `face: "Top"\|"top"\|"+Y"\|Enum.NormalId…`; `both=true` iki yöne büyütür (2×delta), aksi halde karşı yüz sabit | parts | R "Resize" | min boyut 0.001 |
| `set(targets, property, value)` | herhangi bir BasePart özelliği | parts | R "Set <prop>" | `"could not set <prop>: <err>"` |
| `paint(targets, color: Color3)` | | parts | R "Paint" | |
| `material(targets, material, variant?)` | `Enum.Material` veya ad string; `variant: string?` → MaterialVariant | parts | R "Material" | geçersiz ad → set hatası |
| `surface(targets, surfaceType, face?)` | `Enum.SurfaceType`/ad; `face` nil/"All" = 6 yüz | parts | R "Surface" | |
| `anchor(targets, on?)` | `on` vars. true (`on ~= false`) | parts | R "Anchor" | |
| `collide(targets, on?)` | vars. true | parts | R "Collision" | |
| `transparency(targets, value)` | 0–1'e kırpılır | parts | R "Transparency" | |
| `weld(targets)` | | `{WeldConstraint}` (ad "YunoWeld", hepsi ilk parçaya) | R "Weld" | |
| `unweld(targets)` | | silinen eklem sayısı | R "Unweld" | WeldConstraint + JointInstance |
| `group(targets, name?)` | vars. "Group" | Model | R "Group" | boşsa `"nothing to group"` |
| `ungroup(targets)` | Model/Folder | serbest kalan çocuklar | R "Ungroup" | konteyner silinir |
| `duplicate(targets, offset?)` | `Vector3?` | kopyalar (Archivable=false olsa da) | R "Duplicate" | |
| `delete(targets)` | | silinen root sayısı | R "Delete" | |
| `add(targets, kind, props?)` | `kind`: Mesh/SpecialMesh, Decal, Texture, PointLight, SpotLight, SurfaceLight, Fire, Smoke, Sparkles, Attachment; `props` özellik tablosu | oluşturulanlar | R "Add <kind>" | bilinmeyen kind → `"unknown kind … (use …)"`; Mesh=Brick, Texture 4×4 stud |

### Generators
| Fonksiyon | Parametreler | Dönüş | Undo | Notlar / hatalar |
|---|---|---|---|---|
| `gapFill(a?, b?, opts?)` | a/b = BasePart veya kenar `{Vector3, Vector3}`; ikisi nil = ilk iki seçili parça. `opts = { thickness? (vars. ref parçanın en küçük boyutu, min 0.05), up = Vector3.yAxis, parent?, look?: BasePart, material?, color? }` | `{WedgePart}` ("GapFill") | R "Gap Fill" | `"gapFill: select two parts…"`, `"gapFill expects two BaseParts or two edges…"` |
| `resizeAlign(part, face, target, opts?)` | `target: BasePart\|Vector3`; `opts = { targetFace?, mode = "outer"\|"inner"\|"center" }` (vars. outer) | BasePart | R "Resize Align" | part BasePart değil; paralel yüzler; hedef karşı yüzün arkasında → hata |
| `stairs(opts?)` | STAIR_DEFAULTS: `type="straight"\|"spiral", count=10, stepHeight=1, stepDepth=1.5, width=6, radius=3, turn=360, clockwise=false, solid=false, railing=false, railHeight=3, material=Concrete, color=(163,162,165)`; ek: `from/to: Vector3` (düz: adım sayısı/boyutu türetilir), `position, direction (vars. 0,0,-1), origin: CFrame, parent (vars. Workspace), name="Stairs"` | `(Model, {BasePart})` | R "Stairs" | aynı yükseklik/dikey hizalı noktalar → assert |
| `redupe(targets, opts?)` | REDUPE_DEFAULTS: `mode="linear"\|"circular"\|"grid", count=5, offset (vars. seçim genişliği X), rotation=Vector3.zero (derece/kopya, birikir), scale=1 (birikir), space="local"\|"world", axis="Y", angle=360, radius=10, center?, orient=true, grid=Vector3(3,1,3), spacing (vars. boyut+1)` | kopyalar | R "ReDupe" | `"redupe: nothing selected"`, >2000 kopya → hata |
| `archimedes(part, opts?)` | `part`: Instance veya liste (ilki). ARCHIMEDES_DEFAULTS: `angle=15, count=nil (=halkayı kapat: round(360/|angle|)-1), axis="Y", forward?, reverse=false, alignment="inside"\|"outside"\|"center"` | kopyalar | R "Archimedes" | `"archimedes: select a part first"`, forward=axis, >2000 |

### Scatter / Details
| Fonksiyon | Parametreler | Dönüş | Undo | Notlar |
|---|---|---|---|---|
| `brush(opts)` | BRUSH_DEFAULTS: `radius=8, density=4, spacing=4, rotation={0,360}, scale={1,1}, align=true, wobble=0, sink=0, ignoreWater=true, ignoreInvisible=true, folderName="YunoBrush"`; zorunlu `position: Vector3`; `assets` (vars. seçim), `normal?, parent?, exclude?, erase?` | `{PVInstance}` (Workspace.YunoBrush, etiket "YunoBrush") | R "Brush" / `erase=true` → R "Brush Erase" | `"brush: opts.position (Vector3) is required"`, assets boş |
| `erase(opts)` | `{ position (zorunlu), radius = 8, parent? }` | silinen sayı | R "Brush Erase" | |
| `details(folder?)` | vars. `ServerStorage.YunoDetails` | şablon listesi (ada göre sıralı) | — | salt okunur |
| `placeDetail(template, where, opts?)` | template = Instance veya kütüphanedeki ad (`opts.library` ile başka klasör); `where: CFrame\|Vector3`; `opts = { normal (Vector3 için, vars. yukarı), randomRotation = {min,max}\|n, scaleRange, scale, angle, align, parent (vars. Workspace.YunoDetails) }` | PVInstance | R "Place Detail" | `"placeDetail: no detail named …"`, where tipi hatası |

### Surfaces / terrain
| Fonksiyon | Parametreler | Dönüş | Undo | Notlar |
|---|---|---|---|---|
| `texture(targets, opts)` | `{ texture = id\|"rbxassetid://…" (sayı otomatik çevrilir), faces = "all"\|{yüz}\|yüz, studsPerTile = 4\|Vector2, offset: Vector2?, transparency = 0, color: Color3?, kind = "Texture"\|"Decal", replace = true, materialVariant?, material? }` | `{Texture\|Decal}` (ad `YunoTexture_<Yüz>`, öznitelik `YunoTexture`) | R "Easy Texture" | texture boşsa yalnız material/variant uygulanır. **Decal asset id'sini çözmez** (Catalog.resolve sadece UI'da) |
| `clearTextures(targets)` | | silinen sayı (yalnız `YunoTexture` öznitelikliler) | R "Clear Textures" | |
| `toWater(targets, opts?)` | `{ material = Water (Enum veya ad), deleteParts = true }` | `{ filled, removed }` | R "Part to Terrain" | Ball/Cylinder/Wedge/Block |

### Particles
`particles(action, a, b)` (`Api.ModuleScript.luau:207`)
| Eylem | Dönüş | Undo | Notlar |
|---|---|---|---|
| `particles("list")` | preset adları `{string}` | — | builtin + proje (`ReplicatedStorage.Shared.VFX`) + kütüphane (`ServerStorage.YunoLibrary`) + kullanıcı |
| `particles("apply", preset, targets?)` | oluşturulan Attachment/emitter'lar | R "Apply particles <ad>" | target BasePart veya Attachment olmalı. **`ReplicatedStorage.Shared.VfxCodec` gerekir**; yoksa `"…the preset could not be built (is ReplicatedStorage.Shared.VfxCodec in this place?)"` |
| `particles("open", effectName)` | true | — | widget'ı açar, Particles bölümünde efekti önizler |
| `particles("emit", targets?, count = 20)` | emitter sayısı | — | `ParticleEmitter:Emit` |
| diğer | hata `"particles: unknown action … (list \| apply \| open \| emit)"` | | |

Builtin preset listesi (`Core/PresetStore.ModuleScript.luau:141-361`): **Fire, Smoke, Sparks, Impact, Magic Aura, Teleport,
Slash Trail, Explosion, Healing, Electric** (10). Kategoriler: All, Fire, Smoke, Magic, Impact, Energy, Utility, User (+ "Library").
Kullanıcı presetleri plugin ayarı `userPresets` (JSON, ≤100 adet, ≤180 KB). Aynı adda kullanıcı preseti builtin'i ezer.

### BNW araçları (Core/Build/Bnw)
`scope`: `nil` = Selection (boşsa hata `"select something first (or use the whole place)"`), `"place"` = 15 servis
(Workspace, ReplicatedStorage, ReplicatedFirst, ServerStorage, ServerScriptService, StarterGui, StarterPack, StarterPlayer,
Lighting, SoundService, Teams, TextChatService, MaterialService, Chat, LocalizationService), Instance veya liste.

| Fonksiyon | Parametreler | Dönüş | Undo |
|---|---|---|---|
| `securityScan(scope?, opts?)` | `opts = { signature = true }` (false = imza kontrolü yok) | `(results, stats)`; results = `{ instance, path, className, severity "high"\|"medium"\|"low", reasons, isScript }`, stats = `{ scanned, scripts, high, medium, low }` | — (salt okunur) |
| `deleteFlagged(scope?, minSeverity = "high")` | yeniden tarar, bayraklı **script**leri siler (yalnız imza eksik olanları asla) | sayı | R "Delete flagged scripts" |
| `stampSignatures(scope?)` | imza satırını ilk kod satırına koyar (`--!` direktiflerinin altına); ScriptEditorService:UpdateSourceAsync, olmazsa `.Source` | `(stamped, alreadyOk)` | R "Stamp signature" |
| `cleanModels(targets, opts?)` | CLEAN_DEFAULTS `scripts, remotes, guis, sounds, prompts, anchor = true; decor = false; shadows = true; shadowSize = 2; fidelity = "Box"\|"Hull"\|"Keep"` | stats tablosu | R "Model Cleaner" |
| `transferAppearance(source?, target?, opts?)` | nil,nil = 1. ve 2. seçili; `{ clothes, face, bodyColors, accessories, replace }` hepsi true | stats `{ clothes, face, bodyColors, accessories, accessoriesLoose, notes }` | R "Appearance transfer" |
| `paving(targets, opts?)` | `{ variant = "BNW_SidewalkPaver", fallback = "Pavement", color? }` | `(count, variantName?)` | R "Paving" |
| `matchTop(targets, ref: BasePart)` | üst yüzeyleri ref'in üstüne eşitler | sayı | R "Match height" |
| `snapFlush(targets, ref, face = "Top")` | ref yüzüne temas ettirir | sayı | R "Snap flush" |
| `audit(opts?)` | `{ minY = -50 }` | report `{ services, emptyFolders, unanchored, backups, duplicates, belowY, minY }` | — |
| `migrationInventory(opts?)` | `{ post = true \| "http://…", roots? }` (true → `http://127.0.0.1:34874/inventory`) | `(json, csv, posted?)` | — |
| `migrationApply(data, opts?)` | `data`: JSON metni \| tablo \| `"server"`/nil (→ GET `127.0.0.1:34874/idmap`); `opts = { dryRun = true, includeWorkspace = true, resolveDecals = true, server? }` | report | yalnızca `dryRun=false` iken R "Migration apply". Not: decal çözümü (InsertService:LoadAsset) dry run'da da çalışır |
| `gameIdsCheck(json?)` | GameIds / MenuConfig modüllerini eski id'lere karşı kontrol | report `{ placeId, gameId, creatorType, creatorId, groupOwned, rows, problems }` | — |

Varsayılan eski id'ler (`Bnw.DEFAULT_OLD_IDS`): 10775520977, 104255633318157, 117083627063274.

### Misc
| Fonksiyon | Dönüş | Undo |
|---|---|---|
| `select(targets)` | `Selection:Get()` | — (Selection değişir, undo yok) |
| `ping()` | `"1.0.0"` (`Api.VERSION`) | — |
| `help()` | metin (aşağıda) | — |

## `ping()` / `help()` çıktısı

`ping()` → `1.0.0`  (not: HTTP köprüsünün sürümü ayrı: `Core/Bridge.VERSION = "2.1.0"`)

`help()` →
```
Yuno Editor API 1.0.0 (targets = nil for the selection, an Instance or a list):
  move(targets, offset: Vector3, space?: 'world'|'local')
  rotate(targets, axis: 'X'|'Y'|'Z'|Vector3, degrees, pivot?: Vector3, space?)
  resize(targets, face: 'Top'|..|'+X', delta, both?: boolean)
  set(targets, property, value)
  paint(targets, Color3)
  material(targets, Enum.Material|name, variant?)
  surface(targets, Enum.SurfaceType|name, face?)
  anchor(targets, on?) / collide(targets, on?) / transparency(targets, n)
  weld(targets) / unweld(targets) / group(targets, name?) / ungroup(models)
  duplicate(targets, offset?: Vector3) / delete(targets)
  add(targets, 'Mesh'|'Decal'|'Texture'|'PointLight'|'SpotLight'|'SurfaceLight'|'Fire'|'Smoke'|'Sparkles'|'Attachment', props?)
  gapFill(a?, b?, { thickness?, up?, parent?, material?, color? })
  resizeAlign(part, face, target: BasePart|Vector3, { targetFace?, mode = 'outer'|'inner'|'center' }?)
  stairs({ from?, to?, position?, direction?, type = 'straight'|'spiral', count, stepHeight, stepDepth, width, radius, turn, clockwise, solid, railing, railHeight, material, color, parent? })
  redupe(targets, { mode = 'linear'|'circular'|'grid', count, offset, rotation, scale, space, axis, angle, radius, center, orient, grid, spacing })
  archimedes(part, { angle = 15, count?, axis = 'Y', forward?, reverse?, alignment = 'inside'|'outside'|'center' })
  brush({ position, normal?, assets? (= selection), radius, density, spacing, rotation = {min,max}, scale = {min,max}, align, wobble, erase? })
  erase({ position, radius })
  details(folder?) -> templates / placeDetail(template|name, CFrame|Vector3, { randomRotation, scaleRange, scale, angle, align, normal, parent })
  texture(targets, { texture, faces = 'all'|{...}, studsPerTile = 4|Vector2, transparency, color, kind = 'Texture'|'Decal', replace = true, materialVariant? }) / clearTextures(targets)
  toWater(targets, { material = 'Water', deleteParts = true })
  particles('list') | particles('apply', preset, targets?) | particles('open', name) | particles('emit', targets?, count?)
  securityScan(scope?, { signature })  scope = nil (selection) | 'place' -> (results, stats) / deleteFlagged(scope?, minSeverity?)
  stampSignatures(scope?) -> (stamped, alreadyOk)
  cleanModels(targets, { scripts, remotes, guis, sounds, prompts, anchor, decor, shadows, shadowSize, fidelity = 'Box'|'Hull'|'Keep' })
  transferAppearance(source?, target?, { clothes, face, bodyColors, accessories, replace })
  paving(targets, { variant = 'BNW_SidewalkPaver', fallback = 'Pavement' }) / matchTop(targets, refPart) / snapFlush(targets, refPart, face?)
  audit({ minY = -50 }) -> report
  migrationInventory({ post = true | url }?) -> (json, csv, posted)
  migrationApply(json | table | 'server', { dryRun = true, includeWorkspace = true, server? }) -> report
  gameIdsCheck(json?) -> report
  select(targets) / ping() / help()
```

## Doku kataloğu (`Core/Build/Catalog.ModuleScript.luau`, Easy Texture)
Kategoriler: All, Brick, Stone, Concrete, Wood, Tiles, Metal, Roof, Road, Nature. `id` = görsel id (Texture'a doğrudan verilir), `decal` = Creator Store decal id.

| Ad | Kategori | image id | decal id |
|---|---|---|---|
| Red Brick | Brick | 776946459 | 776946464 |
| Grey Brick | Brick | 15620953131 | 15620953153 |
| Cinder Block | Brick | 931769168 | 931769171 |
| Masonry | Stone | 6740514463 | 6740514470 |
| Medieval Wall | Stone | 1144137798 | 1144137800 |
| Cobblestone | Stone | 5419844700 | 5419844712 |
| Cobblestone Street | Stone | 11383060593 | 11383060605 |
| Concrete | Concrete | 96554931 | 96554932 |
| Concrete 2 | Concrete | 136513881 | 136513882 |
| Concrete 3 | Concrete | 4761962186 | 4761962193 |
| Concrete 4 | Concrete | 778928933 | 778928938 |
| Wood Planks | Wood | 4608235913 | 4608235921 |
| Wooden Planks 2 | Wood | 1376511676 | 1376511680 |
| Hardwood | Wood | 2859045471 | 2859045477 |
| Floor Tiles | Tiles | 180558594 | 180558595 |
| Floor Tiles 2 | Tiles | 2155311451 | 2155311463 |
| Travertine Tiles | Tiles | 11068456527 | 11068456549 |
| Sterile Tiles | Tiles | 5419910007 | 5419910032 |
| Floor Plate | Metal | 5419824291 | 5419824318 |
| Metal Plate | Metal | 5419827317 | 5419827342 |
| Wooden Shingles | Roof | 1497101270 | 1497101291 |
| Shingles | Roof | 14755402982 | 14755403002 |
| Shingles 2 | Roof | 14755353404 | 14755353431 |
| Asphalt | Road | 15297542972 | 15297542981 |
| Tarmac | Road | 97753996575436 | 87840019421269 |
| Gravel | Road | 293008056 | 293008057 |
| Grass | Nature | 7568838412 | 7568838452 |
| Realistic Grass | Nature | 8386665917 | 8386665943 |
| Grass 2 | Nature | 230613909 | 230613910 |
| Grass 3 | Nature | 456403759 | 456403761 |


Ayrıca `Core/TextureCatalog.ModuleScript.luau` (üretilmiş, VFX için): 600 doku, 10 kategori × 60 (Smoke, Fire, Sparks, Energy,
Magic, Water, Dust, Impact, Trails, Swirl); 14 "project", 587 "library". API'den doğrudan erişilmez (UI'da Textures / Easy Texture "VFX").

## Mevcut `tools/YUNO_EDITOR_API.md` ile farklar

**Belgede eksik (pluginde var, köprüden çağrılabilir):**
`set` (tabloda var ama yalnız örnek), `select`, `particles("open", name)`, `securityScan`, `deleteFlagged`, `stampSignatures`,
`cleanModels`, `transferAppearance`, `paving`, `matchTop`, `snapFlush`, `audit`, `migrationInventory`, `migrationApply`,
`gameIdsCheck` — yani tüm "BNW tools" bloğu (13 fonksiyon) belgede yok.

**Belgede yanlış / eksik açıklanan:**
* "Each call = one undo step" — `details`, `audit`, `securityScan`, `gameIdsCheck`, `migrationInventory`, `migrationApply` (dry run),
  `particles list/open/emit`, `select`, `ping`, `help` kayıt yapmaz.
* Kaynak repo `lacin0/plugin/YunoEditor` ve `docs/YUNO_EDITOR.md` artık diskte yok; .rbxm içindeki `docs` klasörü de boş.
  Tek kaynak bu çıkarılan `src\`.
* `particles("apply")` BNW place'inde büyük olasılıkla çalışmaz: `ReplicatedStorage.Shared.VfxCodec` gerekir; projenin
  `src/shared` klasöründe yalnız `Hello.luau` var ve Rojo `Shared` altındaki bilinmeyenleri siler.
* `texture` Decal asset id'sini görsel id'ye **çevirmez** (sadece UI `Catalog.resolve` yapar); API'ye image id verilmeli.
* `Y.VERSION` / `Y.FUNCTIONS` istemciden okunamaz (her anahtar Invoke'a gider).
* `ping()` = 1.0.0 (API sürümü); Settings/HTTP köprüsü 2.1.0.

**Pluginde var ama köprüye açık değil (modül içi):** `Ops.reflectance`, `Bnw.matchThickness`, `Bnw.anchorList`, `Bnw.destroyList`,
`Bnw.setKeys`, `Bnw.inventory(roots)` ayrıntıları, `Catalog.list/resolve/materialVariants`, `TextureCatalog.*`,
`PresetStore.saveUser/deleteUser/renameUser/saveToProject`, `EffectModel.*` (newEffect, toDefinition…), `Runtime` etkileşimli araçlar.

## Bilinen tuzaklar
* `particles("list")`: `ServerStorage.YunoLibrary` varsa ve `ReplicatedStorage.Shared.VfxCodec` yoksa
  `PresetStore.ModuleScript.luau:561` `WaitForChild` ile **sonsuza kadar bekler** (çağrı geri dönmez).
* `particles("apply")` içinde `EffectModel.applyTo` hatası yutulur (yalnız `warn`), boş liste döner.
* Bindable üzerinden dönen tablolarda Instance'lar korunur; karışık anahtarlı tablolar (ör. sayı+string) bozulabilir.

## v1.1.0 (2026-11-26) — yeni köprü fonksiyonları
Kaynak: `src\YunoEditor\Core\Build\Extra.ModuleScript.luau` (yeni) + `Api.ModuleScript.luau`. Derleme: `build\YunoEditor_v1.1.0.rbxm`
(kurulum `build\INSTALL.md`). `ping()` → `"1.1.0"`. Studio'da canlı test EDİLMEDİ (yalnız çevrimdışı derleme/sözdizimi kontrolü).

| Fonksiyon | Undo | Açıklama |
|---|---|---|
| `importFbx({ confirm = true, r15 = true, place = true, position?, expectedHeight?, fixScale?, anchor?, name? })` → rapor | yerleştirme 1 adım (içe aktarma/yükleme geri alınamaz) | `Plugin:ImportFbxRigAsync(isR15)` (PluginSecurity, eski rig içe aktarıcı): Studio'nun kendi dosya seçicisi açılır, kullanıcı **tek** `.fbx` seçip onaylar. `confirm = true` yoksa hata (mesh/dokular kullanıcının hesabına **yüklenir**, CLAUDE.md §2). Aynı anda ikinci çağrı reddedilir; asla döngüyle çağırma. İptal → `{ cancelled = true }`. Rig'siz statik mesh'i reddedebilir → hata metni File > Import 3D (Ctrl+M) + `placeImported` önerir. `place = false` → yalnız içe aktarır. |
| `placeImported(target?, { position = (5000,0,5000), expectedHeight?, fixScale = false, anchor?, name?, parent? })` → rapor | 1 adım | `target = nil` → seçimdeki ilk öğe. Alt-orta noktayı `position`'a taşır, boyutu ölçer. Humanoid/Bone/Motor6D varsa karakter sayılır (beklenen boy 6 stud). Oran >3 veya <1/3 → `scaleSuspect` + `suggestedFactor`; ~100× = cm uyarısı (`FBX_SCALE_UNITS`). Beklenen boy yoksa en uzun kenar >2000 stud → şüpheli. `fixScale = true` → yalnız Model'de `ScaleTo`. Rapor: `name, path, className, isCharacter, sizeBefore, size {x,y,z}, heightStuds, expectedHeight, scaleSuspect, suggestedFactor, scaled, position, parts, meshParts, bones, motor6Ds, humanoid, anchoredParts, notes`. |
| `vfxCodecCheck()` → rapor | — (salt okunur) | `shared, vfxCodec, vfxFolder, vfxModules, yunoLibrary, libraryEffects, otherCodec (Modules/ServerStorage'daki başka VfxCodec), listWorks, listIncludesLibrary, listHungIn100, applyWorks, rojoOwnsShared, notes`. Codec'i `require` ETMEZ. Not: BNW'de Rojo `Shared`'i `src/shared`'a eşler, elle konan VfxCodec senkronda silinir → çözüm `src/shared/VfxCodec.luau` (+ `src/shared/VFX/*.json`). Projede VfxCodec kaynağı şu an hiçbir yerde yok. |
| `rigCheck(rig?, { expectedHeight = 6.09 }?)` → `{ ok, problems, warnings, stats }` | — | Varsayılan `ReplicatedStorage.CharacterRig.BNWFighterYBot`. **Problem:** Humanoid yok/çoklu, Animator yok, HumanoidRootPart yok, PrimaryPart ≠ HRP, RigKind YBot/R15 dışı, 52 mixamorig kemiğinden eksik/çift/yanlış ebeveynli (harita `tools/bone_rig/ybot/rest_ybot.json`, `Hips` → `BoneRoot`), BoneRoot yok, MeshPart yok, boy beklenenin %70–140'ı dışında, imzasız script. **Uyarı:** RigKind yok (şablonda olmayabilir; oyun karakterde ayarlıyor), HRP çapalı / CollisionGroup ≠ `BNWFighter` / boyut ≠ 2×5.8×1.2, fazla kemik, bone rig'de Motor6D, `BoneRootWeld` / `Alpha_Surface` / `Alpha_Joints` yok, rig içinde script. RigKind `R15` (veya kemik yoksa) → 15 standart R15 Motor6D adı denetlenir. `stats`: path, hipHeight, rigType, hrpSize, hrpAnchored, hrpCollisionGroup, rigKind, bones, motor6Ds, skeleton, expectedBones, missingBones, extraBones, parts, meshParts, anchoredParts, size, heightStuds, modelScale, scripts. |
| `signatureAudit(scope?)` → `({ { path, className } }, { scripts, signed, unsigned, unreadable })` | — | `scope` = nil (Selection) / `"place"` (securityScan ile aynı servis listesi `Bnw.SERVICES`) / Instance / liste. `Bnw.walk` + `Bnw.hasSignature` (`--!` satırları atlanır; ilk kod satırı birebir imza olmalı). |

**Hata düzeltmesi:** `particles("list")` artık asılmaz. `PresetStore.libraryPresets` `WaitForChild` yerine `FindFirstChild` +
`pcall(require)` kullanır; VfxCodec yoksa/yüklenemezse kütüphane atlanır, `warn` basılır. `particles("list")` → `(isimler, libraryError?)`
(ikinci değer = neden atlandığı; sorun yoksa `nil`). Yeni: `PresetStore.libraryError()`. "Bilinen tuzaklar"ın ilk maddesi 1.1.0'da geçersiz.
