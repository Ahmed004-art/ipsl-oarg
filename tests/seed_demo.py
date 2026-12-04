"""Seeds a realistic, clearly fictional demo dataset (accounts end in @demo.ipsl.sl).
SUPABASE_URL=... SUPABASE_SECRET_KEY=... python tests/seed_demo.py"""
import json, os, urllib.request, urllib.error, datetime as dt

URL = os.environ["SUPABASE_URL"].rstrip("/"); SEC = os.environ["SUPABASE_SECRET_KEY"]
PW = os.environ.get("DEMO_PASSWORD", "Demo#2026ipsl")


def call(m, p, b=None, extra=None):
    h = {"apikey": SEC, "Authorization": "Bearer " + SEC, "Content-Type": "application/json", "Prefer": "return=representation"}
    if extra: h.update(extra)
    r = urllib.request.Request(URL + p, data=json.dumps(b).encode() if b is not None else None, headers=h, method=m)
    try:
        with urllib.request.urlopen(r) as x:
            t = x.read(); return json.loads(t) if t else None
    except urllib.error.HTTPError as e:
        raise SystemExit(f"{m} {p} -> {e.code} {e.read()[:300]}")


def user(email, name, org=None, role="applicant", phone=None, district=None, nin=None):
    u = call("POST", "/auth/v1/admin/users", {"email": email, "password": PW, "email_confirm": True, "user_metadata": {"full_name": name}})
    call("PATCH", f"/rest/v1/profiles?id=eq.{u['id']}", {"role": role, "organization": org, "phone": phone, "district": district, "national_id": nin})
    return u["id"]


def ago(days): return (dt.datetime.now(dt.timezone.utc) - dt.timedelta(days=days)).isoformat()


aminata = user("aminata.sesay@demo.ipsl.sl", "Aminata Sesay", "Salone Agro Foods Ltd", phone="+232 76 412 908", district="Western Area Urban", nin="SL-NIN-88213045")
mohamed = user("mohamed.bangura@demo.ipsl.sl", "Mohamed Bangura", "Freetown Code Labs", phone="+232 77 220 115", district="Bo")
isatu = user("isatu.koroma@demo.ipsl.sl", "Isatu Koroma", "Kono Creative Studio", phone="+232 88 301 774", district="Kono")
examiner = user("fatmata.kamara@demo.ipsl.sl", "Fatmata Kamara", "OARG – Examination Division", role="examiner")
registrar = user("ibrahim.conteh@demo.ipsl.sl", "Ibrahim Conteh", "OARG – Registrar General", role="admin")

TABLE = {"copyright": "copyrights", "trademark": "trademarks", "patent": "patents", "industrial_design": "industrial_designs",
         "software": "software_registrations", "business_name": "business_names"}
FEE = {"copyright": 1, "trademark": None, "patent": 5, "industrial_design": 2, "software": 1, "business_name": 1}
PATH = ["submitted", "under_examination", "published", "registered"]


def app(owner, t, title, desc, detail, parties, final, days_ago, pay=True, notes=None):
    a = call("POST", "/rest/v1/applications", {"applicant_id": owner, "ip_type": t, "title": title, "description": desc, "status": "draft"})[0]
    call("POST", f"/rest/v1/{TABLE[t]}", {**detail, "application_id": a["id"]})
    call("POST", "/rest/v1/application_parties", [{**p, "application_id": a["id"]} for p in parties])
    if pay and final != "draft":
        amount = FEE[t] if FEE[t] else 1 + len(detail.get("nice_classes", [1]))
        call("POST", "/rest/v1/payments", {"application_id": a["id"], "payer_id": owner, "amount_sle": amount, "official_fee_sle": amount,
             "method": "monime", "provider": "monime", "transaction_ref": f"IPSL-DEMO{a['id'][:6].upper()}", "status": "verified",
             "paid_at": ago(days_ago), "completed_at": ago(days_ago)})
    if final != "draft":
        steps = PATH[: PATH.index(final) + 1] if final in PATH else ["submitted", "under_examination", final]
        for s in steps:
            patch = {"status": s}
            if s == "under_examination": patch["examiner_id"] = examiner
            call("PATCH", f"/rest/v1/applications?id=eq.{a['id']}", patch)
        call("PATCH", f"/rest/v1/applications?id=eq.{a['id']}", {"submitted_at": ago(days_ago)})
        call("PATCH", f"/rest/v1/status_history?application_id=eq.{a['id']}&to_status=eq.submitted", {"changed_at": ago(days_ago)})
    for n in notes or []:
        call("POST", "/rest/v1/examiner_notes", {"application_id": a["id"], "author_id": examiner, "note": n, "is_internal": False})
    return a["id"]


app(aminata, "trademark", "SALONE GOLD", "Premium Sierra Leonean rice and cassava flour brand.",
    {"mark_text": "SALONE GOLD", "mark_type": "combined", "nice_classes": [30, 31], "goods_services": "Rice, cassava flour, gari; fresh agricultural produce", "colors_claimed": "Gold, green"},
    [{"role": "owner", "full_name": "Salone Agro Foods Ltd", "address": "12 Wilkinson Road, Freetown"}], "registered", 160)
app(aminata, "business_name", "Salone Agro Foods", "Agro-processing and export of local staples.",
    {"business_type": "Sole proprietorship", "nature_of_business": "Agro-processing", "principal_address": "12 Wilkinson Road, Freetown"},
    [{"role": "proprietor", "full_name": "Aminata Sesay"}], "registered", 200)
app(aminata, "patent", "Solar-Powered Cassava Dryer", "Low-cost solar dryer reducing post-harvest losses.",
    {"patent_kind": "invention", "technical_field": "Agricultural machinery", "abstract": "A modular solar drying cabinet with passive airflow channels that dries cassava chips in under 8 hours without fuel.",
     "claims": "1. A drying apparatus comprising a solar collector, a perforated tray stack and passive vents.\n2. The apparatus of claim 1 wherein the trays are bamboo."},
    [{"role": "inventor", "full_name": "Aminata Sesay"}, {"role": "inventor", "full_name": "Dr. Sahr Mattia"}], "under_examination", 34)
app(aminata, "copyright", "Rhythms of Freetown (Album)", "Ten-track Afro-pop album.",
    {"work_type": "musical", "creation_date": "2026-03-14", "is_published": True, "language": "Krio / English"},
    [{"role": "author", "full_name": "Aminata Sesay"}], "info_requested", 21, notes=["Please upload the signed producer agreement for tracks 4 and 7."])
app(mohamed, "software", "KlinSalone – Waste Collection App", "Open-source app connecting households with waste collectors.",
    {"version": "2.1.0", "languages": "Dart, PostgreSQL", "license_spdx": "MIT", "repository_url": "https://github.com/example/klinsalone", "is_open_source": True, "dpg_score": 9},
    [{"role": "developer", "full_name": "Mohamed Bangura"}, {"role": "developer", "full_name": "Hawa Turay"}], "registered", 120)
app(mohamed, "trademark", "FREETOWN CODE", "Technology training and software services brand.",
    {"mark_text": "FREETOWN CODE", "mark_type": "word", "nice_classes": [41, 42], "goods_services": "Coding bootcamps; software development services"},
    [{"role": "owner", "full_name": "Freetown Code Labs"}], "published", 75)
app(mohamed, "copyright", "Learn Dart in Krio (eBook)", "Programming textbook written in Krio.",
    {"work_type": "literary", "is_published": False, "language": "Krio"}, [{"role": "author", "full_name": "Mohamed Bangura"}], "draft", 0, pay=False)
app(isatu, "industrial_design", "Kono Bamboo Lounge Chair", "Curved bamboo lounge chair with woven raffia seat.",
    {"product": "Lounge chair", "locarno_class": "06-01", "novelty_statement": "Single-piece steam-bent bamboo frame with interlocking joints and no metal fasteners."},
    [{"role": "designer", "full_name": "Isatu Koroma"}], "published", 68)
app(isatu, "copyright", "Diamonds & Dust (Photography Series)", "Documentary photo series on artisanal mining in Kono.",
    {"work_type": "photographic", "creation_date": "2025-11-02", "is_published": True, "language": "—"},
    [{"role": "author", "full_name": "Isatu Koroma"}], "registered", 95)
app(isatu, "trademark", "KONO CRAFT", "Handmade furniture and crafts brand.",
    {"mark_text": "KONO CRAFT", "mark_type": "word", "nice_classes": [20], "goods_services": "Furniture, bamboo and raffia goods"},
    [{"role": "owner", "full_name": "Kono Creative Studio"}], "submitted", 6)
app(isatu, "business_name", "Kono Creative Studio", "Design studio.",
    {"business_type": "Partnership", "nature_of_business": "Furniture design and crafts", "principal_address": "Koidu Town, Kono"},
    [{"role": "proprietor", "full_name": "Isatu Koroma"}, {"role": "proprietor", "full_name": "Abu Kanu"}], "rejected", 48,
    notes=["Name is identical to an existing registered business name (BN-2019-04412)."])

t = call("POST", "/rest/v1/support_tickets", {"user_id": aminata, "subject": "When will my patent examination finish?", "category": "application"})[0]
call("POST", "/rest/v1/ticket_messages", {"ticket_id": t["id"], "author_id": aminata, "body": "Hello, I filed my solar dryer patent last month. How long does examination usually take?"})
call("POST", "/rest/v1/ticket_messages", {"ticket_id": t["id"], "author_id": examiner, "body": "Hi Aminata, patent examination typically takes 3–6 months. Your file is currently under substantive examination."})
call("POST", "/rest/v1/support_tickets", {"user_id": isatu, "subject": "Payment deducted but status pending", "category": "payment"})
print("demo data seeded")
