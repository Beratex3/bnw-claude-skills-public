# Yuno Editor 1.1.0 — güvenli kurulum ve geri dönüş

Dosya: `tools\yuno_editor\build\YunoEditor_v1.1.0.rbxm` (49 script). Şu an kurulu olan: 1.0.0.
Kurulumu **sen** yaparsın; ajanlar Plugins klasörüne dokunmaz (Studio o klasörü canlı yeniden yükler).

## Kurulum
1. Studio'daki işini kaydet. Mümkünse Studio'yu kapat.
2. Eski plugini Plugins klasörünün **dışına** yedekle (PowerShell):
   ```powershell
   New-Item -ItemType Directory -Force "$env:USERPROFILE\Documents\YunoEditor_backup" | Out-Null
   Copy-Item "$env:LOCALAPPDATA\Roblox\Plugins\YunoEditor.rbxm" "$env:USERPROFILE\Documents\YunoEditor_backup\YunoEditor_v1.0.0.rbxm"
   ```
3. Yeni dosyayı **aynı adla** kopyala (eskinin üzerine yazar). Plugins klasöründe iki Yuno Editor dosyası bırakma — widget kimliği çakışır:
   ```powershell
   Copy-Item "<BNW proje klasörü>\tools\yuno_editor\build\YunoEditor_v1.1.0.rbxm" "$env:LOCALAPPDATA\Roblox\Plugins\YunoEditor.rbxm" -Force
   ```
4. Studio'yu aç (açıksa kapatıp yeniden aç).

## Test (komut çubuğu veya MCP `execute_luau`)
```lua
local Y = require(game:GetService("CoreGui"):WaitForChild("YunoEditor"))
print(Y.ping())                         --> 1.1.0
print(game:GetService("HttpService"):JSONEncode(Y.vfxCodecCheck()))
local r = Y.rigCheck()                  -- ReplicatedStorage.CharacterRig.BNWFighterYBot
print(r.ok, table.concat(r.problems, " | "), table.concat(r.warnings, " | "))
local list, stats = Y.signatureAudit("place")
print(stats.scripts, stats.unsigned)    -- imzasız script yolları: list[i].path
print(Y.particles("list"))              -- artık asılmaz; 2. değer = kütüphane hatası (varsa)
```
Bunların hepsi salt okunurdur (place'i değiştirmez).

> **Ban/uyarı döneminde (ör. 2026-11-27 09:20'ye kadar) `importFbx` testini ATLA.** Ajanlar `importFbx`'i asla kendileri çağırmaz; yalnızca kullanıcı, dosya başına onayla. Önce Blender'da dokusuz (düz renk materyal) export et.

`importFbx` testini **yalnızca gerçekten yüklenecek, temiz, tek bir dosya** ile yap: mesh ve dokular hesabına yüklenir
(kan, çıplak gövde dokusu, gerçek yüz, logo **asla**). `Y.importFbx({ confirm = true })` → Studio dosya seçicisi açılır, tek dosya seç;
model `(5000, 0, 5000)` test alanına konur, boy/ölçek raporu döner. İçe aktarıcı dosyayı reddederse: File > Import 3D (Ctrl+M) ile tek
dosya al, modeli seç, `Y.placeImported(nil, { fixScale = true })`.

## Geri dönüş
1. Studio'yu kapat.
2. ```powershell
   Copy-Item "$env:USERPROFILE\Documents\YunoEditor_backup\YunoEditor_v1.0.0.rbxm" "$env:LOCALAPPDATA\Roblox\Plugins\YunoEditor.rbxm" -Force
   ```
3. Studio'yu aç, `Y.ping()` → `1.0.0`.
