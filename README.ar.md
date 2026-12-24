# 🩺 Windows PC Doctor `v2.0.0` — منظومة فحص وتشخيص وصيانة ويندوز المعيارية (AI Agent Suite)

[![Release: v2.0.0](https://img.shields.io/badge/Release-v2.0.0-2563EB.svg)](./CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)
[![Platform: Windows 10/11](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-0078D6.svg)](#)
[![Read-Only First](https://img.shields.io/badge/Safety-فحص%20قراءة%20فقط%20مُوثق%20بالـ%20AST-16A34A.svg)](#قوانين-الأمان-الحديدية)

> **حوّل أي وكيل ذكاء اصطناعي (Antigravity / Claude Code / Cursor / Codex / Gemini CLI) إلى مهندس أنظمة ويندوز خبير.**  
> الإصدار الجديد **`v2.0.0`** يجمع بين **منهجية الـ 7 مراحل الشاملة** وبين **منظومة معيارية جديدة من 6 مهارات تشخيص مستقلة تخرج JSON منظم + محرك ربط أسباب جذرية (Cross-Module Correlation Engine)**، مبنية على **تقييم علمي لـ 12 مستودعاً مفتوح المصدر** ومثبتة بـ **نتائج حقيقية مستمرة على مدار 4 أسابيع كاملة**!

🌐 **[Read in English (README.md)](./README.md)** | ⭐ **[شاركنا تقييمك ونتائج جهازك قبل وبعد!](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**

---

## 🆕 الجديد في الإصدار `v2.0.0`

1. **6 مهارات تشخيص مستقلة للقراءة فقط (`skills/`):**
   - `security-audit` (الأمان والتوقيعات الرقمية وDefender)
   - `disk-space-audit` (مساحات الأقراص والـ Temp والـ CrashDumps + فحص عميق اختياري)
   - `performance-audit` (المعالج، خطة الطاقة، ASPM/USB، وسجلات الأعطال وWER `0x193`/`0x141`)
   - `ram-audit` (الرام عبر `psutil` + الـ Commit + فحص Single/Dual-Channel + كشف فخ USB Pagefile)
   - `software-updates-audit` (حصر تحديثات `winget` للقراءة فقط بدون تثبيت تلقائي)
   - `hardware-health-audit` (صحة الأقراص SMART وكارت الشاشة والبطارية و`smartctl` الاختياري)
   - كل مهارة تُخرج **JSON موحّد** مطابق للمعيار [`schemas/module-output.schema.json`](./schemas/module-output.schema.json).
2. **محرك ربط الأسباب الجذرية ([`scripts/correlate_and_report.ps1`](./scripts/correlate_and_report.ps1)):**
   - يربط الأدلة بين الـ 6 وحدات ([`docs/CORRELATION_RULES.md`](./docs/CORRELATION_RULES.md)) بدل التعامل مع كل رقم كعطل منفصل (مثلاً: ربط تلف توقيع `Acrotray.exe` بوجود تحديث رسمي متاح لـ Adobe Acrobat في `winget`، وربط أخطاء الهارد الخارجي `51/129/153` بامتلاء بارتيشناته `1.5%`!).
   - كل توصية إصلاح ملزمة بـ **6 عناصر**: الدليل، الأثر المتوقع، المخاطر، المتطلبات، موافقة المستخدم، وطريقة التراجع (Rollback).
3. **مصفوفة تقييم 12 مستودعاً عالمياً ([`docs/TOOL_EVALUATION_MATRIX.md`](./docs/TOOL_EVALUATION_MATRIX.md)):**
   - فحصنا `osquery`، `wazuh`، `czkawka`، `gdu`، `bleachbit`، `glances`، `LibreHardwareMonitor`، `phoronix-test-suite`، `psutil`، `winget-cli`، `topgrade`، و`smartmontools` — واخترنا الخفيف والآمن فقط ووثقنا سبب استبعاد الأدوات الثقيلة أو التدميرية!

---

## 📊 نتائج حقيقية موثّقة على مدار 4 أسابيع (قبل ← اليوم 1 ← أسبوعين ← 4 أسابيع)

التفاصيل الكاملة في [`examples/sample-audit-walkthrough.md`](./skills/windows-pc-doctor/examples/sample-audit-walkthrough.md):

| المؤشر | قبل الفحص | بعد اليوم الأول | مراجعة بعد أسبوعين | مراجعة بعد 4 أسابيع (`v2.0.0`) |
| :--- | :---: | :---: | :---: | :---: |
| **المساحة الفاضية على `C:`** | `7.38 GB` | **`49.50 GB`** (`+42.1 GB`) | `23.48 GB` *(مع مشاريع جديدة)* | **`17.43 GB`** (`+5.46 GB` تنظيف آمن) |
| **كراش الذاكرة (`Event 2004`)** | `41` مرة | **`0`** | **`0`** | **`0`** *(شهر كامل بدون كراش!)* |
| **أخطاء PCIe (`WHEA-17` أثناء العمل)** | `155` مرة | **`0`** | **`0`** | **`0`** *(شهر كامل صافي!)* |
| **شاشات زرقاء `BSOD` / فصل مفاجئ** | موجود | **`0`** | **`0`** | **`0`** |
| **موديل Chrome AI المخفي** | `3.98 GB` | **`0 GB`** | **`0 GB`** | **`0 GB`** |
| **استهلاك Windows Updates الشهري** | `10–15 GB` | Metered ON | **`0.73 GB`** | **`2.11 GB`** *(لقط شبكة Wi-Fi جديدة)* |
| **فقدان بيانات أو ملفات شخصية** | — | **`0`** | **`0`** | **`0`** |

---

## 🚀 التثبيت والتشغيل السريع

### تثبيت كل المهارات بضغطة واحدة (PowerShell)
```powershell
git clone https://github.com/KHALEDRABBAH/windows-pc-doctor.git
cd windows-pc-doctor
.\install.ps1
```
*(أو `.\install.ps1 -Target all` للتثبيت على Antigravity وClaude Code وCursor وCodex تلقائياً).*

### تشغيل محرك الفحص المعياري الموحّد مباشرة (للقراءة فقط — ~20 ثانية)
```powershell
.\scripts\correlate_and_report.ps1 -RunAllModules
```
هيطلعلك فوراً ملفات الـ JSON الستة + التقرير الموحّد الجاهز في `reports\PC_HEALTH_REPORT.md` بدون ما يغيّر حرف واحد في جهازك!

---

## ⭐ شاركنا رأيك وتجربتك على GitHub!
- 📝 **[اكتب تقييمك ونتائج جهازك (قبل وبعد)](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**
- 💡 **[اقترح مشكلة ويندوز وحلها نضيفهم للمهارة](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=pitfall-submission.yml)**
- 🐛 **[بلّغ عن أي مشكلة أو ملاحظة](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=bug-report.yml)**

## 📜 الرخصة
مفتوح المصدر تحت رخصة **MIT** © 2026 [Khaled Rabbah](https://github.com/KHALEDRABBAH)
