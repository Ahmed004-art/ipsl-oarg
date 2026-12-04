# IP-SL — Digital Public Goods Legal Compliance & IP Registration System

Web and mobile system for the **Office of the Administrator and Registrar General (OARG), Sierra Leone**.
Applicants register copyrights, trademarks, patents, industrial designs, software and business names online,
pay with mobile money via Monime, track examination live, and receive QR-verifiable certificates.

**Live:** https://ipsl-oarg.vercel.app

## Stack
| Layer | Technology |
|---|---|
| Web + Android + Windows client | Flutter 3.50 (Riverpod, go_router) |
| Database / Auth / Storage / Realtime | Supabase (PostgreSQL + Row-Level Security) |
| Payments | Monime Checkout (Orange Money, Afrimoney, cards) via Supabase Edge Functions |
| Hosting / CI | GitHub Actions → Vercel |

## Features
- Role-based portals: **Applicant**, **Examiner**, **Registrar (Admin)**
- Multi-step applications for 6 IP types, Nice classification, live trademark similarity check
- Secure document upload (private bucket, signed links, type/size validation)
- Live payments, official PDF receipts, renewals
- Examination workflow, IP Gazette with 60-day opposition window
- PDF certificates with QR verification, public register search
- Legal Compliance Hub: IP finder, licence advisor, DPG Standard self-assessment, legal guides
- Notifications (realtime), help desk, FAQ, reports (charts, PDF/CSV), audit logs, data backup

## Repository layout
```
ipsl_app/            Flutter application
supabase/*.sql       Database schema & migrations (run in order)
supabase/functions/  Edge Functions (monime-checkout, monime-webhook)
.github/workflows/   CI/CD to Vercel
```

## Deployment
Pushing to `main` builds the Flutter web app on GitHub Actions and deploys it to Vercel.
Required repository secrets: `VERCEL_TOKEN`, `VERCEL_ORG_ID`, `VERCEL_PROJECT_ID`.
Server-side secrets (`MONIME_ACCESS_TOKEN`, `MONIME_SPACE_ID`, `MONIME_WEBHOOK_SECRET`) live only in Supabase.

## Licence
MIT — released as an open Digital Public Good.
