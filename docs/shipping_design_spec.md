# Shipping Design Spec — Memoria v120 (18.11.2026 AAB)

Kaynak: `C:\Users\benhi\OneDrive\Desktop\120 sürüm son 18.11.2026 yüklendi\app-release.aab`
Web bundle: `base/assets/public/assets/index-C9dYWbyD.js` + `index-BP_YIPo4.css`
Not: PRD'deki `index-KzzjYhxE.js` hash'i eskidir; bu dosya **gerçek yayınlanan sürümdür**.

> Uyarı: `J(theme, a)` = `rgba(accentRGB, a)`. Accent RGB aşağıdaki "Accent" tablosundadır.

## 1. Tema kimlikleri (KRİTİK)

| Flutter (şu an) | Shipping (gerçek) |
|---|---|
| `light` | `light` |
| `dim` | `dim` |
| `midnight` (varsayılan) | `midnight` (varsayılan) |
| `glass` | `glass` |
| `pistachio` ❌ | **`sage`** ✅ |
| `rose` ❌ | **`blossom`** ✅ |

`lib/core/constants/app_constants.dart:24` yorumu ("sage / blossom yoktur") **yanlıştır**.
Açık tema kümesi: `light`, `glass`, `blossom`. Koyu tema: `dim`, `midnight`, `sage`.

## 2. Accent / gradient çiftleri

| Tema | color | strong | edge | foreground |
|---|---|---|---|---|
| light | `#6d50ad` | `#513783` | — | — |
| dim | `#c8afff` | `#9b72d3` | — | — |
| midnight | `#ffc850` | `#b87824` | — | — |
| glass | `#946b31` | `#805c2a` | `#b88a45` | `#8A6229` |
| sage | `#A8B99F` | `#5D7863` | — | — |
| blossom | `#E85D88` | `#C94A73` | — | `#AD3F64` |

`sendBg` = `linear-gradient(135deg, edge||color 0%, strong 100%)` (glass/sage/blossom/light/dim/midnight hepsi `Ur()` kullanır).

## 3. Token tabloları (Flutter `ThemeTokens` alanlarıyla eşleştirilmiş)

### light
```
appBg        #eeedf3   (DÜZ renk — gradyan YOK)
cardBg       #f7f6fa
cardBgFocus  #fcfbfe
cardBorder   rgba(109,80,173,.12)
cardShadow   0 4px 12px rgba(65,50,100,.04)
cardShadowFocus 0 8px 24px rgba(65,50,100,.08)
dateText     rgba(30,20,60,0.9)
dayText      rgba(80,60,140,0.72)
entryBg      rgba(255,255,255,0.25)
entryText    rgba(10,8,20,0.98)
entryTime    #71687e
emptyText    #71687e
inputBubbleBg #ffffff
inputFocusBg #ffffff
navBorder    rgba(109,80,173,.3)
secondaryText #6e657d
danger       #A93226
modalBg      rgba(255,255,255,0.94)
highlight    #6d50ad
```
### dim
```
appBg #211e2a · cardBg #2b2736 · cardBgFocus #3B2F4C
cardBorder rgba(200,175,255,.1) · cardShadow 0 4px 12px rgba(10,8,18,.12)
dateText rgba(255,255,255,0.92) · dayText rgba(255,255,255,0.55)
entryBg rgba(255,255,255,0.06) · entryText #f0edf5 · entryTime #b9b1c7
emptyText #b9b1c7 · inputBubbleBg #40394e · inputFocusBg #484058
navBorder rgba(200,175,255,.28) · secondaryText #bdb5ca · danger #F08A7E
modalBg rgba(31,24,45,0.94) · highlight #c8afff
```
### midnight (varsayılan)
```
appBg #18181d · cardBg #23242a · cardBgFocus #292a31
cardBorder rgba(255,200,80,.1) · cardShadow 0 4px 12px rgba(0,0,0,.16)
cardShadowFocus 0 8px 24px rgba(0,0,0,.24)
dateText rgba(255,255,255,0.95) · dayText rgba(255,200,80,.8)
entryBg rgba(255,255,255,0.02) · entryText #eeeef2 · entryTime #a5a5af
emptyText #a5a5af · inputBubbleBg #34353c · inputFocusBg #3b3c44
navBorder rgba(255,200,80,.24) · secondaryText #c0bbc8 · danger #F5998C
modalBg rgba(25,25,31,0.96) · highlight #ffc850
```
### glass
```
appBg linear-gradient(145deg,#eee7da 0%,#f6f1e7 48%,#ece4d6 100%)
phoneBg rgba(250,246,236,.56) · phoneBlur blur(20px)
cardBg rgba(248,242,229,.64) · cardBgFocus rgba(250,245,233,.82)
cardBlur blur(16px)   ← TEK blur'lu tema
cardBorder rgba(184,138,69,.24) · cardBorderFocus rgba(184,138,69,.38)
cardShadow 0 4px 12px rgba(75,55,28,.05)
dateText rgba(39,33,24,0.96) · dayText rgba(91,76,54,0.72)
entryBg rgba(255,251,241,0.76) · entryText rgba(35,30,23,0.98) · entryTime #796548
inputBubbleBg rgba(255,251,241,.88) · inputFocusBg #fffdf7
navBorder rgba(148,107,49,.28) · secondaryText #6d604d · danger #A8442F
modalBg rgba(247,242,232,0.88) · modalBlur blur(32px)
highlight #946b31 (edge #b88a45)
blob1/2/3 radial-gradient (bkz. kaynak)
```
### sage (≈ Flutter'ın pistachio'su)
```
appBg #131b15 · cardBg #1c2b20 · cardBgFocus #233528
cardBorder rgba(168,185,159,.12) · cardShadow 0 6px 18px rgba(5,12,8,.35)
dateText #eaf5ec · dayText rgba(168,185,159,.75)
entryBg rgba(168,185,159,.06) · entryText #eaf5ec · entryTime #95b59e
emptyText #95b59e · inputBubbleBg #293f30 · inputFocusBg #304b39
navBorder rgba(168,185,159,.24) · secondaryText #a3c2b0 · danger #E48271
modalBg rgba(20,32,25,0.94) · highlight #A8B99F
```
### blossom (≈ Flutter'ın rose'u)
```
appBg #FFF8F5 · cardBg #FCECF1 · cardBgFocus #F9DFE8
cardBorder rgba(232,93,136,.18) · cardShadow 0 4px 12px rgba(232,93,136,.06)
cardBorderFocus rgba(201,74,115,0.32)
dateText #3D2635 · dayText #AD3F64
entryBg #FFF2F6 · entryText #3D2635 · entryTime #AD3F64
emptyText #8a5a6e · inputBubbleBg #ffffff · inputFocusBg #ffffff
navBorder rgba(232,93,136,.3) · secondaryText #AD3F64 · danger #A62D51
modalBg rgba(255,245,247,0.94) · highlight #E85D88
blob1/2/3 radial-gradient (bkz. kaynak)
```

## 4. Layout / ölçü değerleri

| Özellik | Shipping değer |
|---|---|
| Kart genişliği | `min(380px, 92vw)` |
| Kart border-radius | `28px` |
| Not (entry) radius | `18px` |
| Kart padding | `16px` |
| Composer yüksekliği | `42px` (placeholder varken), giriş `48px` (≤600px'de `42px`) |
| Zar / Gönder butonu | `48×48` (≤600px'de `42×42`) |
| Modal blur | `blur(30px)` (glass `32px`) |
| Not görünümü | `.day-card-preview-content` opacity `.6` |
| Yıl etiketi min yükseklik | `22px` (ResizeObserver ile) |
| Animasyon | `scaleUp .25s cubic-bezier(0.16,1,0.3,1)` |
| Font | `Outfit` (variable, 100–900), fallback system |

## 5. Flutter ile mevcut farklar (yapılacaklar)

1. **`pistachio` → `sage`, `rose` → `blossom`** IDs, i18n anahtarları ve `premiumThemeIds` güncellenmeli. Gerçek Play Store SKU'ları **`theme_adacayi`** (sage/forest) ve **`theme_sakura`** (blossom)'dır; `theme_sage` / `theme_blossom` AAB'de bulunmaz. Ödül süreleri de tema başınadır (`memoria_sage_reward_until_v1`, `memoria_blossom_reward_until_v1`).
2. **Tüm renk token'ları** yukarıdaki tablolarla değişmeli. PRD'deki renkler (ör. light `#e8eaf6` gradyan, midnight `#121218`, glass `#e9e0ce`) shipping ile **uyuşmuyor**.
3. **Gradyanlar**: shipping'de yalnızca `glass` `appBg` gradyanına sahip; `light` düz `#eeedf3`. Flutter'da light/pistachio/rose'da gradyan var → kaldırılmalı.
4. **Kart blur'u**: shipping'de `cardBlur: none` (sadece glass `blur(16px)`). Flutter `DayCard`'da her temaya `BackdropFilter` uyguluyor → kaldırılmalı / sadece glass'e özel olmalı. Bu aynı zamanda önceki incelemedeki performans endişesini de çözer.
5. **Odaklanmış kart** ayrı bir renk kullanıyor (`cardBgFocus`, `cardBorderFocus`, `cardShadowFocus`); Flutter sadece opacity+blur değiştiriyor. Yeni token alanları eklenmeli.
6. **`emptyText`, `danger`, `caret`, `inputFocusBg`, `inputFocusBorder`, `phoneBg/phoneBorder/phoneBlur`, `modalBlur`** token'ları Flutter `ThemeTokens`'a eklenmeli.
7. `viewportFraction: 0.84` yerine hedef genişlik `min(380px, 92vw)` olmalı (ekran genişliğinin ~%92'si).
