# Yuno Editor — Mimari, güvenlik taraması, yeniden derleme tarifi

Kaynak: `YunoEditor.rbxm` kopyası (orijinal `%USERPROFILE%\AppData\Local\Roblox\Plugins\YunoEditor.rbxm` DOKUNULMADI).
Çıkarma: `extract.luau` (Lune 0.11.1 — 0.10.5 yolu `robloxmodel\tools\lune` artık yok; başka bir oturumun
`scratchpad\lunex\lune.exe` kopyası kullanıldı). 48 script, 19 246 satır. Ağaç: `TREE.txt`. Kaynaklar: `src\` (`<Ad>.<ClassName>.luau`).
Script dışı örnekler: yalnızca Folder'lar (`Core`, `Core/Build`, `Sections`, boş `docs`). Bindable/UI/Value yok (hepsi çalışma anında oluşturulur).

## Sürüm ve yazar
* `Api.VERSION = "1.0.0"` (`ping()`), HTTP köprüsü `Bridge.VERSION = "2.1.0"`.
* Help/Settings: "Yuno Editor by 13xBlister (Discord: Berqt1)".
* İmza satırı `-- Scripted By 13xBlister Discord Acc:Berqt1` **48/48 dosyanın 1. satırında var**.
* Toolbar ikonu `rbxassetid://74821908403573`, profil resmi `rbxassetid://79162995741649`.

## Nasıl derlenmiş
Rojo ile. Kanıtlar: ana script yorumu "Rojo builds this folder into one plugin Script with the modules as children (docs/YUNO_EDITOR.md)",
Bridge yorumu "Started once by init.server.luau", Help'te `plugin/YunoEditor/docs/YUNO_EDITOR.md`, `docs/YUNO_ARCHITECTURE.md`,
`tools/vfx_bridge.py`, `tools/build_texture_catalog.py`, `assets/ui/plugin/icons/make_icons.py`. Yani eski repo yapısı:
`plugin/YunoEditor/init.server.luau` + `App.luau`, `Core/…`, `Sections/…`; `rojo build plugin.project.json -o YunoEditor.rbxm`.
Bu repo artık yok → çıkarılan `src\` tek kaynak.

## Modül haritası
| Modül | Görev |
|---|---|
| `YunoEditor` (Script, plugin girişi) | Toolbar "Yuno Editor" + buton, dock widget `YunoEditor` (460×720, sağ), `host` (ayar, undo `history.record`, selection), 17 PluginAction kısayolu, `Api.serve()`, `Bridge.start()`, Unloading temizliği |
| `App` | Kabuk: başlık, kenar çubuğu, sayfa yönlendirici; `KNOWN` bölüm listesi + `Sections/` içine atılan ek modülleri otomatik bulur; `App.SETTINGS` (bridgePort 34873, liveSync, reduceMotion, cardSize, previewSpot); `App.loadBuild()` → `ctx.Build` |
| `Ui` (2432 satır) | Bileşen kütüphanesi (SliderRow, Section, TextField, dropdown, toast, modal…) |
| `Theme`, `Anim`, `Icons` | Tasarım token'ları, tween yardımcıları (reduceMotion), ikon id'leri |
| `Core/State` | Anahtar/değer deposu + sinyaller (section, effect, target, playing, command, bridgeStatus…) |
| `Core/Bridge` | **HTTP** köprüsü `http://127.0.0.1:34873` (`tools/vfx_bridge.py`): `/ping`, `/commands` (1 sn/3 sn yoklama), `/save` — VFX JSON'larını diske yazmak için. CoreGui API'siyle ilgisi yok |
| `Core/Build/Api` | **Programatik API + CoreGui köprüsü** (BindableFunction dağıtımı) |
| `Core/Build/Util` | `record` (undo), `list/parts/roots`, yüz/eksen yardımcıları, bounds, raycast, folder |
| `Core/Build/Ops` | F3X tarzı işlemler, Easy Texture, Part→Water |
| `Core/Build/Generators` | Gap Fill, Resize Align, Stairs, ReDupe, Archimedes |
| `Core/Build/Scatter` | Brush/erase, Detail Placer, detay kütüphanesi |
| `Core/Build/Bnw` | BNW araçları: güvenlik taraması, imza damgası, Model Cleaner, görünüm aktarımı, paving, audit, migration (envanter, id map, GameIds kontrolü), yerel sunucu `127.0.0.1:34874` |
| `Core/Build/Catalog` | Easy Texture yüzey dokuları (30) + decal→image çözümü |
| `Core/Build/Runtime` | Viewport aracı çalışma zamanı (`plugin:Activate`, fare/klavye olayları, ghost klasörü Camera altında) |
| `Core/Build/ToolKit` | Builder bölümleri için sayfa yardımcıları |
| `Core/EffectModel` | Efekt örnekleri ↔ VfxCodec tanımları, `applyTo` |
| `Core/PresetStore` | Builtin (10) / proje / kütüphane / kullanıcı presetleri |
| `Core/Preview` | `Workspace.YunoPreview` (Archivable=false) önizleme döngüsü |
| `Core/PropertySchema` | Inspector'daki düzenlenebilir VFX özellikleri |
| `Core/SectionKit` | Kütüphane bölümlerinin ortak yardımcıları |
| `Core/TextureCatalog` | Üretilmiş 600 VFX dokusu |
| `Sections/*` (25) | UI sayfaları: Building, Brush, GapFill, ResizeAlign, Stairs, ReDupe, EasyTexture, Water, Archimedes, Details, Security, ModelTools, Paving, Audit, Migration, ParticleEditor, Emitters, Textures, Properties, Presets, Meshes, Sounds, Scripts, Settings, Help |

## UI / toolbar yapısı
* Toolbar "Yuno Editor" → tek buton (widget aç/kapa). Widget ilk gösterildiğinde `App.mount` (tembel kurulum).
* Kenar çubuğu sırası: Building(1) … Details(10), BNW: Security(12), Model Tools(13), Paving(14), Place Audit(15), Migration(16);
  "Particles" grubu (sekme şeridi): Particle Editor, Emitters, Textures, Properties, Presets, Meshes, Sounds, Scripts (20–27);
  altta Settings(100), Help(101). Bilinmeyen modüller order 50 ile eklenir.
* Bölüm sözleşmesi: modül `{ id, title, icon, order, tip?, mount(container, ctx) }` döndürür; `ctx = { host, State, Ui, Theme, Anim, Icons,
  Core = {Bridge, Preview, EffectModel, PropertySchema, TextureCatalog, PresetStore}, Build = {Api, Ops, …}, open, settings, toast }`.
* PluginAction'lar: YunoEditorToggle, …Building, …Brush, …GapFill, …ResizeAlign, …Stairs, …ReDupe, …Texture, …Water, …Archimedes,
  …Details, …Particles, …Security, …ModelTools, …Paving, …Audit, …Migration.

## Köprü dağıtımı — yeni fonksiyon nereye eklenir
`Core/Build/Api.ModuleScript.luau`:
1. `Api.serve()` (satır 412) `CoreGui.YunoEditorBridge.OnInvoke = function(name, ...) assert(canServe(name)) return Api[name](...) end`.
2. `canServe` (satır 407) = `Api`'deki her fonksiyon (serve/unserve/setParticleCore hariç). **Kayıt tablosu yok.**
3. Yeni fonksiyon = `Api.yeniAd = function(...) return record("Ad", Modul.fn, ...) end` + `Api.FUNCTIONS` listesine (satır 348) bir
   satır (yalnız `help()` metni için). İş mantığı `Ops/Generators/Scatter/Bnw`'ye, undo'yu `Util.record` sarar.
4. Plugin yeniden yüklendiğinde `Api.serve()` yeniden çalışır; istemci modülü dinamik (`__index`) olduğu için değişiklik gerekmez.

## Güvenlik taraması (CLAUDE.md §6) — SONUÇ: TEMİZ, arka kapı yok
| Kontrol | Bulgu |
|---|---|
| Sayısal `require(<id>)` / gizlenmiş id | **Yok.** Tüm `require`'lar `script.Parent:WaitForChild(...)`. |
| `loadstring`, `getfenv/setfenv` | Yalnız tarayıcı kural metni olarak: `Core/Build/Bnw.ModuleScript.luau:179-182` (string desenleri), çalıştırma yok. |
| Obfuscation (base64/hex/`string.char`, 300+ sütun) | **Yok.** 300+ karakterli satır yok; `string.char` yalnız Bnw:198 tespit kuralında. |
| HttpService | `Core/Bridge.ModuleScript.luau:80` → yalnız `http://127.0.0.1:<port>` (vars. 34873), plugin yüklenince 1–3 sn'de bir yoklar (`YunoEditor.Script.luau:177`). `Bnw.ModuleScript.luau:1306` → vars. `http://127.0.0.1:34874`; `migrationInventory({post=url})`/`migrationApply(…,{server=url})` çağıranın verdiği URL'ye gidebilir (yalnız açık çağrıyla). Webhook/Discord/IP sorgusu yok. JSONEncode/Decode: EffectModel:104, PresetStore:469/483, Bnw:936/968 (yerel). |
| InsertService:LoadAsset | `Core/Build/Catalog.ModuleScript.luau:95`, `Bnw.ModuleScript.luau:1006` — decal id → görsel id çözümü; model hemen `Destroy`. Meşru. |
| MarketplaceService / TeleportService | Yok (yalnız tarama kuralı metni Bnw:185-186). |
| Gizli admin / whitelist / kick-ban | Yok. `Players` yalnız `Sections/Scripts` şablon metinlerinde (oyun içi efekt script'leri: AutoDestroy, EmitOnHit, FollowPlayer, AttachToCharacter, LoopEffect, RandomizeColor, SizePulse, PlaySoundOnEmit), yalnız kullanıcı tıklayınca eklenir. |
| Sahte Studio diyaloğu | Yok. "recover/cookie/password" kelimeleri yalnız sahte GUI **tespit** listesi (Bnw:190). |
| Yüklemede Workspace yazımı | **Yok.** Yüklemede: toolbar/widget, `CoreGui.YunoEditorBridge` + `CoreGui.YunoEditor` (Archivable=false), `_G.YunoEditor`, HTTP yoklama. `Workspace.YunoPreview` yalnız Particle önizlemesinde, `YunoBrush`/`YunoDetails` yalnız araç kullanılınca. |
| `.Source` yazımı | `Api:432` (CoreGui istemci modülü), `Bnw:105-115` (imza damgası, ScriptEditorService), `Sections/Scripts:450` (şablon ekleme) — hepsi kullanıcı eylemi. |
| Dikkat (düşük risk) | `PresetStore.ModuleScript.luau:510` ve `EffectModel.ModuleScript.luau:43-51` place'teki `ReplicatedStorage.Shared.VFX/*` ve `Shared.VfxCodec` ModuleScript'lerini **plugin yetkisiyle require eder** — place'e kötü niyetli bu adda modül konursa plugin bağlamında çalışır. Toolbox modeli eklerken bu isimlere dikkat. |

İçerik: kan/gore ile ilgili isim/doku yok (`blood|gore|splat` araması boş).

## Güvenli tarif: yeni köprü fonksiyonu ekleyip .rbxm'i Lune ile yeniden derleme (YALNIZCA TARİF — canlı dosya yeniden derlenmedi)
1. Studio'yu kapatmadan önce bile çalışılabilir: **asla** `...\Roblox\Plugins\YunoEditor.rbxm` üzerinde çalışma; kopya kullan (`<out>\YunoEditor.rbxm`).
2. Değişikliği `src\YunoEditor\Core\Build\Api.ModuleScript.luau` (ve gerekiyorsa Ops/Bnw) üzerinde yap; 1. satırdaki imza kalsın.
   Örnek:
   ```lua
   function Api.reflectance(targets: any, value: number)
       return record("Reflectance", Ops.reflectance, parts(targets), value)
   end
   -- Api.FUNCTIONS içine: "reflectance(targets, n)",
   ```
3. `rebuild.luau` (çıktı klasöründe, girdiler argümanla):
   ```lua
   -- Scripted By 13xBlister Discord Acc:Berqt1
   local fs = require("@lune/fs")
   local roblox = require("@lune/roblox")
   local process = require("@lune/process")
   local inFile, srcRoot, outFile = process.args[1], process.args[2], process.args[3]
   local roots = roblox.deserializeModel(fs.readFile(inFile))
   local function walk(inst, path)
       local p = path .. "/" .. inst.Name
       if inst:IsA("LuaSourceContainer") then
           local f = srcRoot .. path .. "/" .. inst.Name .. "." .. inst.ClassName .. ".luau"
           if fs.isFile(f) then inst.Source = fs.readFile(f) end
       end
       for _, c in inst:GetChildren() do walk(c, p) end
   end
   for _, r in roots do walk(r, "") end
   fs.writeFile(outFile, roblox.serializeModel(roots))
   ```
   Çalıştır: `lune.exe run rebuild.luau <out>\YunoEditor.rbxm <out>\src <out>\YunoEditor.new.rbxm`
   (yeni bir ModuleScript eklemek için `roblox.Instance.new("ModuleScript")`, `.Name`, `.Source`, `.Parent` ile ağaca ekle.)
4. Doğrula: yeni dosyayı `extract.luau` ile ayrı klasöre tekrar çıkar, `diff -r` ile yalnız beklenen değişiklik olduğunu gör;
   imza satırı ve script sayısı (48) korunmalı.
5. Kurulum kullanıcının işi: Studio'da çalışma kaydedildikten sonra orijinali yedekle (Plugins klasörü **dışına**), yeni dosyayı
   `YunoEditor.rbxm` adıyla Plugins'e kopyala, Studio'yu yeniden başlat (ya da plugin yeniden yüklenir). `Y.ping()` ve
   `Y.help()` ile yeni satırı kontrol et.
6. Uzun vadede: `src\`'yi Rojo düzenine (`init.server.luau` + `.luau` modüller) çevirip ayrı bir `plugin.project.json` ile
   `rojo build` kullanmak daha temiz; ama oyunun `default.project.json`'ına **eklenmemeli** (Rojo `Shared/Server/Client` altını siler).

## Değişiklik günlüğü
### 1.1.0 — 2026-11-26 (çıktı `build\YunoEditor_v1.1.0.rbxm`, 49 script; kurulu orijinal plugin DEĞİŞMEDİ)
* Yeni modül `Core/Build/Extra` (ModuleScript): `importFbx`, `placeImported`, `vfxCodecCheck`, `rigCheck`, `signatureAudit`.
* `Core/Build/Api`: `VERSION = "1.1.0"`, 5 yeni fonksiyon + `FUNCTIONS` satırları; `particles("list")` 2. dönüş değeri `libraryError`.
* `YunoEditor` (ana Script): `Api.setParticleCore` tablosuna `plugin = plugin` (importFbx → `Plugin:ImportFbxRigAsync`). `canServe` değişmedi.
* `Core/PresetStore`: kütüphane listesinde `WaitForChild("Shared"):WaitForChild("VfxCodec")` → `FindFirstChild` + `pcall(require)`; asılma giderildi, `PresetStore.libraryError()`.
* FBX araştırması: `StudioService:PromptImportFileAsync` yalnız `File` (ham bayt) döndürür, mesh oluşturmaz; `AssetImportService` /
  `AssetImportSession` RobloxScriptSecurity (topluluk plugin'i çağıramaz; `ImportMeshWithPrompt` kaldırılmış). Kullanılabilir tek yol
  `Plugin:ImportFbxRigAsync(isR15)` (PluginSecurity, eski rig içe aktarıcı, kendi dosya seçicisi). Studio'da canlı test EDİLMEDİ.
* Derleme aracı `rebuild.luau` (`lune run rebuild.luau <orijinal.rbxm> src <çıktı.rbxm>`; Plugins klasörüne yazmayı reddeder, `src`'de olup
  modelde olmayan `*.ModuleScript.luau` dosyalarını ekler). Doğrulama: yeni dosya tekrar çıkarıldı → `src` ile birebir; orijinale göre fark
  yalnız Api, PresetStore, ana Script + yeni Extra. Lune `luau.compile`: 49/49 hatasız, 49/49 imzalı.
