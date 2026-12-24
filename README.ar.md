# 🩺 Windows PC Doctor `v2.1.1` — منظومة فحص وتشخيص وصيانة ويندوز المعيارية (AI Agent Suite)

[![CI](https://github.com/KHALEDRABBAH/windows-pc-doctor/actions/workflows/ci.yml/badge.svg)](https://github.com/KHALEDRABBAH/windows-pc-doctor/actions/workflows/ci.yml)
[![Release: v2.1.1](https://img.shields.io/badge/Release-v2.1.1-2563EB.svg)](./CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)
[![Platform: Windows 10/11](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-0078D6.svg)](#)
[![Read-Only First](https://img.shields.io/badge/Safety-فحص%20قراءة%20فقط%20مُوثق%20بالـ%20AST-16A34A.svg)](#قوانين-الأمان-الحديدية)

> **حوّل أي وكيل ذكاء اصطناعي (Antigravity / Claude Code / Cursor / Codex / Gemini CLI) إلى مهندس أنظمة ويندوز خبير.**  
> الإصدار الإنتاجي **`v2.1.0`**: يجمع بين **منهجية الـ 7 مراحل** وبين **6 مهارات تشخيص مستقلة تخرج JSON منظم + محرك ربط أسباب جذرية محصّن ضد التشخيصات الخاطئة** (بدرجات ثقة `confirmed / likely / inconclusive`)، مع **اختبارات CI آلية على GitHub Actions** و**نتائج حقيقية موثّقة على مدار 4 أسابيع كاملة**!

🌐 **[Read in English (README.md)](./README.md)** | 🤖 **[فهرس الذكاء الاصطناعي (`llms.txt`)](./llms.txt)** | 📦 **[عينة JSON قابلة للتحقق](./examples/anonymized-audit-archive/unified_health_report.sample.json)** | ⭐ **[شاركنا تقييمك!](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**

---

## 🆕 التحسينات الهندسية في `v2.1.0` (Production-Ready)

- **إصلاح P0 للحالة العامة (`overall_status`):** تُحسب من أسوأ درجة خطورة بين **كل الوحدات الستة والنتائج المنفردة والربط معاً** — مستحيل إخفاء عطل حرج (زي إيقاف Defender أو تلف هارد) بحالة `healthy`.
- **منع التشخيصات الخاطئة + درجة ثقة `inconclusive`:** النظام بيقول بصراحة *"الأدلة غير كافية"* بدل اختراع سبب جذري! (ربط `CORR-005` فقط عند تطابق اسم البرنامج مع تحديث `winget`، ربط `CORR-002` فقط لأحداث الـ USB المؤكدة، ضبط نافذة `WHEA-17` للجلسة الحالية فقط، وكشف 3 حالات صادقة لقنوات الرام `single_channel_likely / dual_or_multi_channel_likely / unknown`).
- **توصيل حقيقي للأدوات الاختيارية:** تشغيل فعلي لـ `osqueryi --json` و`gdu` / `czkawka_cli` (مع `-DeepScan`) و`smartctl -H -A -j` (عند توفر الصلاحية) مع بدائل ويندوز الرسمية بدون تثبيت عشوائي.
- **مثبّت آمن مع Backup + Shared Runtime:** `install.ps1` ياخد نسخة احتياطية قبل أي تحديث ويثبّت Runtime مستقل في `%USERPROFILE%\.windows-pc-doctor-runtime`.
- **GitHub Actions CI + اختبارات Regression ببيانات اصطناعية** تتحقق تلقائياً من الأمان والـ JSON Schema مع كل تحديث.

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
