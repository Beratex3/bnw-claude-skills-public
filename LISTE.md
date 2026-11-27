# BNW Claude kurulumu — tam liste (2026-11-26)

BNW (gerçekçi Roblox boks oyunu) üzerinde çalışan Claude Code kurulumunda ne var, neyi değiştirdik, nasıl kurulur.
Her şey **güvenlik taramasından geçti**: hook yok, telemetri yok (Blender'da kapalı), API key okuyan/dışarı veri gönderen yok.

**Kurulum yeri:** Claude Code skill'leri `~/.claude/skills/<ad>/` (veya `CLAUDE_CONFIG_DIR/skills/`), ajanlar `~/.claude/agents/`. Skill ve ajanlar yeni bir Claude oturumunda görünür.

---

## 1. Skill'ler (21)

### Roblox / Luau (7)
| Skill | Kaynak (commit) · lisans | İçerik | Bizim değişikliğimiz |
|---|---|---|---|
| **roblox-luau-core** | [TabooHarmony/roblox-brain](https://github.com/TabooHarmony/roblox-brain) · MIT | Luau dil kuralları, JS/Python tuzakları; `references/full.md`. **Merkez (hub):** 24 dosya | Sonuna **hub tablosu** (konu → dosya) ve **BNW skill haritası** eklendi. İçine gömüldü: `references/ext/roblox-dev-skill/` ([MSayib/roblox-dev-skill](https://github.com/MSayib/roblox-dev-skill) e9cc5ba, MIT — 14 referans: networking, security, DataStore, MCP, performans, UI, monetization, legacy API…) ve `references/ext/roblox-luau/` ([gamedev-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) roblox-luau, Apache-2.0 — Script/LocalScript/RunContext). Bunlar ayrı skill değil, gerektiğinde okunan dosyalar (bağlam tasarrufu). |
| **roblox-luau-patterns** | roblox-brain · MIT | Modül yapısı, sahiplik/temizlik, task, pcall; 40 dosya | İçine gömüldü: `references/ext/luau-best-practices/` ([dig1t/skills](https://github.com/dig1t/skills), **lisans yok**) ve `references/ext/roblox-game/` ([brockmartin/roblox-game-skill](https://github.com/brockmartin/roblox-game-skill), **lisans yok** — combat-systems, sharp-edges, tür şablonları). Lisanssız ikisi bu repoda **yok**; kendi repolarından indirilir. |
| **roblox-luau-types** | roblox-brain · MIT | Tip sistemi, `--!strict`, generics | Hub'a bağlantı satırı |
| **roblox-building** | roblox-brain · MIT | Harita/prop inşası, oyuncu ölçüleri, readback | Kurulu olmayan `roblox-security` bağlantısı → gömülü security-hardening.md; hub bağlantısı |
| **roblox-agent-studio** | [m4bwav/roblox-agent](https://github.com/m4bwav/roblox-agent) 2d658f9 · MIT | Studio MCP bağlantısı, playtest-doğrulama döngüsü, bilinen MCP hataları | Açıklama kısaltıldı (908→309 karakter); kırık link düzeltildi; hub bağlantısı |
| **roblox-agent-checks** | m4bwav/roblox-agent 2d658f9 · MIT | `rbx_check.py`: rojo build/sourcemap, selene, stylua, luau-lsp, Lune testi → tek JSON | Açıklama kısaltıldı; kırık link düzeltildi. (`roblox-agent-cloud` bilerek **kurulmadı**: API key ile Roblox sunucusunda kod çalıştırıyor) |
| **yuno-editor** | **Bizim** (bu repo, `skills/yuno-editor/`) | Yuno Editor Studio eklentisini MCP `execute_luau` ile kullanma: 45 + 1.1.0 fonksiyonu (stairs, redupe, brush, texture, particles, securityScan, stampSignatures, rigCheck, signatureAudit, vfxCodecCheck, importFbx…), tuzaklar | — |

### Blender (6) — [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) 1a1cc6c · MIT
| Skill | İçerik |
|---|---|
| **blender-core** | Blender'ı MCP (canlı) veya headless çalıştırma, bpy kalıpları, 5.x API değişiklikleri, `run_in_blender.py` |
| **blender-animation** | Mixamo/BVH retarget (otomatik bone map), bake, root motion, NLA, `retarget.py`, `bake_action.py`, `loop_check.py` |
| **blender-character-rigging** | Rigify, skin, ağırlık, oyun iskeletleri (Roblox R15), `rig_check.py`, `stress_poses.py` |
| **blender-export-pipelines** | Roblox/Unity/Unreal/Godot export ayarları, `export_asset.py` |
| **blender-pipeline-automation** | Toplu dönüştürme, `batch_process.py` |
| **blender-asset-qa** | Model kalite kapısı: normal, z-fighting, UV, ağırlık; `qa_check.py`, `review_shots.py` |

Değişikliğimiz: her birine BNW haritası bağlantısı; `blender-export-pipelines/references/roblox.md`'deki "dokuları toplu yükle" satırı **BNW yükleme yasağıyla** değiştirildi; export sonrası BNW rig/id notu.

### Genel (8)
| Skill | Kaynak · lisans | İçerik |
|---|---|---|
| **caveman**, **megacave**, **ultracave** | [JuliusBrussee/caveman](https://github.com/JuliusBrussee/caveman) · Apache-2.0 | Cevapları kısaltır (3 seviye). Sadece skill; yerel proxy kurulmadı. |
| **doc-digest** | [egorfedorov/claude-context-optimizer](https://github.com/egorfedorov/claude-context-optimizer) · MIT | Uzun belgeyi çalışılabilir özete çevirir |
| **fresh-start** | aynı | Yeni sohbete geçiş notu |
| **project-context** | aynı | Tekrar anlatılan bilgiyi kalıcı talimata çevirir |
| **sharpen-prompt** | aynı | İsteği netleştirir |
| **token-check** | aynı | Token boyutu ölçer |

## 2. Ajanlar (6) — [wshobson/agents](https://github.com/wshobson/agents) c96b5f6 · MIT
`code-reviewer`, `security-auditor`, `architect-review` (comprehensive-review), `debugger` (debugging-toolkit), `error-detective` (error-debugging), `threat-modeling-expert` (security-scanning).
Değişikliğimiz: plugin olarak **değil**, sadece `.md` dosyaları kopyalandı (plugin'lerdeki `npm install -g`/`docker run` komutları gelmesin); "Use PROACTIVELY" ifadeleri ve `model:` satırları silindi; isimlerdeki önekler kısaltıldı.

## 3. MCP sunucuları (2)
```
claude mcp add --scope user Roblox_Studio -- cmd.exe /c "cd /d %LOCALAPPDATA%\Roblox && .\mcp.bat"
claude mcp add --scope user blender -- <uvx yolu> blender-mcp
```
Blender'a telemetri kapatma: `~/.claude.json` → `mcpServers.blender.env.DISABLE_TELEMETRY = "true"`. Blender tarafında `blender_mcp` eklentisi kurulu olmalı. (Git Bash'ten eklerken `MSYS_NO_PATHCONV=1` kullan, yoksa `/c` bozulur.)

## 4. VS Code eklentileri (BNW için)
| Eklenti | Neden |
|---|---|
| `anthropic.claude-code` | Claude Code |
| `evaera.vscode-rojo` | `rojo serve` |
| `johnnymorganz.luau-lsp` | Luau tamamlama/hata (Roblox modu) |
| `johnnymorganz.stylua` | Luau biçimlendirme (kaydederken) |
| `kampfkarren.selene-vscode` | Roblox lint (`selene.toml`: `std = "roblox"`) |
| `jacqueslucke.blender-development` | Blender script'lerini VS Code'dan çalıştırma |
| `ms-python.python` (+ pylance, debugpy) | Python araçlarımız (tools/) |

Tek komutta: `code --install-extension evaera.vscode-rojo johnnymorganz.luau-lsp johnnymorganz.stylua kampfkarren.selene-vscode jacqueslucke.blender-development ms-python.python`

Proje ayarları (BNW reposunda): `.vscode/settings.json` (luau-lsp Roblox modu + Rojo sourcemap, StyLua kaydederken), `.vscode/extensions.json` (önerilen eklentiler), `selene.toml`.

## 5. Bilerek KURULMAYANLAR
claude-code-router (global `settings.json`'u eziyor, OAuth token okuyabiliyor), rtk (bağımsız testte tasarruf yok, çıktıyı bozan hatalar), claude-mem (telemetri açık, `curl|bash`), episodic-memory (hook + MCP + binary), superpowers (hook), roblox-agent-cloud (API key ile sunucuda kod), Roblox resmi Blender eklentisi ve Cautioned/Blender-Animations-Plugin (OAuth + asset yükleme), Asphalt/Mantle (otomatik asset yükleme).

## 6. Herkes için sert kurallar (CLAUDE.md'ye ekle)
- Roblox hesabında 4 moderasyon olayı var: **kan/gore/vücut dokusu/gerçek yüz/telifli ses/logo asla yüklenmez; toplu yükleme yok.**
- Yükleme yapan araçları (Yuno `importFbx`, Studio 3D Importer, `generate_*`, Open Cloud) **ajanlar çağırmaz**; yalnızca kullanıcı, dosya başına onayla; ban/uyarı döneminde hiç.
- Her yeni/düzenlenen script'in 1. satırı: `-- Scripted By 13xBlister Discord Acc:Berqt1`.
- Dış kaynaklı her model/paket/skill kullanılmadan önce taranır (sayısal `require`, `loadstring`, `getfenv`, obfuscation, HttpService, `InsertService:LoadAsset`…).
- Studio/Blender'ı aynı anda tek kişi/ajan kullanır (handoff + Play kilidi dosyaları).
