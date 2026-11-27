# BNW Claude Skills

BNW (gerçekçi Roblox boks oyunu) için Claude Code skill'leri ve araçları.

## İçerik
| Klasör | Ne |
|---|---|
| `skills/yuno-editor/` | Claude Code skill'i: Yuno Editor eklentisini Studio MCP `execute_luau` ile kullanma (45 fonksiyon, BNW güvenlik taraması, imza basma, göç araçları). Kurulum: klasörü `~/.claude/skills/` (veya `CLAUDE_CONFIG_DIR/skills/`) altına kopyala. |
| `yuno-editor-plugin/` | Yuno Editor Studio eklentisinin kaynak kodu (48 script). Orijinal repo kaybolduğu için kurulu `YunoEditor.rbxm`'den Lune ile çıkarıldı (2026-11-26). `ARCHITECTURE.md`: yeni fonksiyon ekleme + yeniden derleme tarifi. `API_FULL.md`: tam API. |
| `tools/kardes_bus/` | İki Claude Code oturumu arasında yerel mesajlaşma (127.0.0.1:47321, sadece stdlib). |
| `LISTE.md` | **Tam liste:** tüm skill/ajan/MCP/VS Code eklentileri, kaynakları, içerikleri, değişikliklerimiz, kurulmayanlar ve kurallar. |
| `SKILL_MAP.md` | BNW boru hattı: Mixamo → Blender → QA → export → Studio → Yuno → kod → kontrol; hangi adımda hangi skill. |

## Birlikte kullanılan dış skill'ler (bu repoda yok, kendi lisanslarıyla)
- [TabooHarmony/roblox-brain](https://github.com/TabooHarmony/roblox-brain) (MIT): roblox-luau-core / patterns / types / building
- [m4bwav/roblox-agent](https://github.com/m4bwav/roblox-agent) (MIT): roblox-agent-checks, roblox-agent-studio
- [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) (MIT): blender-core, -animation, -character-rigging, -export-pipelines, -pipeline-automation, -asset-qa
- [MSayib/roblox-dev-skill](https://github.com/MSayib/roblox-dev-skill) (MIT), [gamedev-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) roblox-luau (Apache-2.0), [dig1t/skills](https://github.com/dig1t/skills) luau-best-practices, [brockmartin/roblox-game-skill](https://github.com/brockmartin/roblox-game-skill): roblox-luau-core hub'ına referans olarak gömülü
- [wshobson/agents](https://github.com/wshobson/agents) (MIT): code-reviewer, security-auditor, architect-review, debugger, error-detective, threat-modeling-expert

## Yuno plugin'i hangi skill'lere entegre?
`yuno-editor` plugin'i (Roblox Studio eklentisi + skill'i) Studio MCP `execute_luau` üzerinden sürülür ve şu skill'lerle birlikte çalışır:

| Entegre olduğu skill | Nasıl |
|---|---|
| **roblox-luau-core** | BNW skill haritasının **5. adımı** (Studio içi inşa/VFX). `yuno-editor`'a hub üzerinden gidilir. |
| **roblox-agent-studio** | Önce Studio MCP bağlantısı + playtest döngüsü kurulur; Yuno çağrıları Edit modunda `execute_luau` ile yapılır. |
| **roblox-building** | Yerleşim/ölçek kuralları roblox-building'den; geometri üretimi Yuno fonksiyonlarıyla (`stairs`, `redupe`, `archimedes`, `brush`). |
| **roblox-agent-checks** | Yuno `securityScan`/`signatureAudit` yaptıktan sonra kod tarafı `rbx_check.py` ile doğrulanır. |

Yuno fonksiyonları (45 + v1.1.0): inşa (move/rotate/stairs/redupe/brush/texture/toWater), **BNW araçları** (`securityScan`, `deleteFlagged`, `stampSignatures`, `cleanModels`, `audit`, `gameIdsCheck`, `migration*`), ve v1.1.0: `rigCheck`, `signatureAudit`, `vfxCodecCheck`, `importFbx`/`placeImported`. Tam liste: `skills/yuno-editor/references/api-full.md`.

## Güvenlik
Hiçbir skill Roblox'a görsel/ses yüklemez. Yuno eklentisi yalnızca 127.0.0.1 (34873 VFX köprüsü, 34874 göç) ile konuşur; tarandı, arka kapı yok.

Scripted By 13xBlister — Discord: Berqt1
