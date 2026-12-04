"""
IP-SL end-to-end system test (Task 9: Unit / Integration / UAT evidence).

Runs the full lifecycle against the LIVE Supabase backend as real users, so
Row-Level Security, triggers and RPCs are exercised exactly as in production.
Only test-account creation/cleanup uses the server key.

  SUPABASE_URL=... SUPABASE_PUBLISHABLE_KEY=... SUPABASE_SECRET_KEY=... python tests/e2e_test.py

Writes tests/test_report.md (test cases, expected and actual results).
"""
import json, os, sys, time, urllib.request, urllib.error, uuid

URL = os.environ["SUPABASE_URL"].rstrip("/")
PUB = os.environ["SUPABASE_PUBLISHABLE_KEY"]
SEC = os.environ["SUPABASE_SECRET_KEY"]
RUN = uuid.uuid4().hex[:6]
results = []


def call(method, path, body=None, tok=None, key=PUB, headers=None, raw=None, ctype="application/json"):
    h = {"apikey": key, "Content-Type": ctype, "Prefer": "return=representation"}
    if tok: h["Authorization"] = "Bearer " + tok
    if headers: h.update(headers)
    data = raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    r = urllib.request.Request(URL + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=60) as x:
            t = x.read()
            return x.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t = e.read().decode()
        try: return e.code, json.loads(t)
        except Exception: return e.code, t


def check(cid, area, desc, expected, ok, actual):
    results.append((cid, area, desc, expected, "PASS" if ok else "FAIL", str(actual)[:160]))
    print(f"[{'PASS' if ok else 'FAIL'}] {cid} {desc} -> {str(actual)[:120]}")


def make_user(label, role="applicant"):
    email = f"e2e.{label}.{RUN}@example.com"
    s, u = call("POST", "/auth/v1/admin/users", {"email": email, "password": "E2e#Pass123", "email_confirm": True,
                "user_metadata": {"full_name": f"E2E {label.title()} {RUN}"}}, SEC, SEC)
    assert s == 200, u
    if role != "applicant":
        call("PATCH", f"/rest/v1/profiles?id=eq.{u['id']}", {"role": role}, SEC, SEC)
    s, t = call("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": "E2e#Pass123"})
    assert s == 200, t
    return {"id": u["id"], "tok": t["access_token"], "email": email}


def main():
    A = make_user("applicant"); E = make_user("examiner", "examiner"); O = make_user("opponent"); ADM = make_user("admin", "admin")
    check("TC01", "Auth", "Sign-in returns session for confirmed user", "JWT issued", bool(A["tok"]), "token ok")
    s, p = call("GET", f"/rest/v1/profiles?id=eq.{A['id']}&select=role,full_name", tok=A["tok"])
    check("TC02", "Auth", "Profile auto-created on sign-up (trigger)", "1 profile, role=applicant", s == 200 and p and p[0]["role"] == "applicant", p)

    # --- security / RLS negative tests
    s, r = call("PATCH", f"/rest/v1/profiles?id=eq.{A['id']}", {"role": "admin"}, tok=A["tok"])
    s2, p2 = call("GET", f"/rest/v1/profiles?id=eq.{A['id']}&select=role", tok=A["tok"])
    check("TC03", "Security", "Applicant cannot self-promote to admin", "role unchanged", p2[0]["role"] == "applicant", r if s >= 400 else p2)
    s, r = call("GET", f"/rest/v1/audit_logs?select=id&limit=1", tok=A["tok"])
    check("TC04", "Security", "Applicant cannot read audit logs", "0 rows", s == 200 and r == [], r)
    s, r = call("POST", "/rest/v1/rpc/admin_stats", {}, tok=A["tok"])
    check("TC05", "Security", "Applicant cannot call admin statistics", "forbidden error", s >= 400, s)

    # --- application for each IP type (draft + detail)
    details = {
        "copyright": {"work_type": "literary", "is_published": False},
        "patent": {"abstract": "A solar cassava dryer.", "claims": "1. A dryer comprising a solar panel.", "technical_field": "Agriculture"},
        "industrial_design": {"product": "Chair", "novelty_statement": "Novel curved bamboo frame"},
        "software": {"version": "1.0", "license_spdx": "MIT", "is_open_source": True},
        "business_name": {"business_type": "Sole proprietorship", "nature_of_business": "Retail", "principal_address": "Freetown"},
        "trademark": {"mark_text": f"SALONE BRAND {RUN}", "mark_type": "word", "nice_classes": [9, 42], "goods_services": "Software"},
    }
    table = {"copyright": "copyrights", "trademark": "trademarks", "patent": "patents", "industrial_design": "industrial_designs",
             "software": "software_registrations", "business_name": "business_names"}
    apps = {}
    for i, (t, d) in enumerate(details.items()):
        s, a = call("POST", "/rest/v1/applications", {"applicant_id": A["id"], "ip_type": t, "title": f"E2E {t} {RUN}", "status": "draft"}, tok=A["tok"])
        s2, _ = call("POST", f"/rest/v1/{table[t]}", {**d, "application_id": a[0]["id"]}, tok=A["tok"])
        apps[t] = a[0]["id"]
        check(f"TC{6+i:02d}", "Applications", f"Create {t} draft with details", "201 + 201", s == 201 and s2 == 201, (s, s2))
    tm = apps["trademark"]
    s, _ = call("POST", "/rest/v1/application_parties", {"application_id": tm, "role": "owner", "full_name": "E2E Owner"}, tok=A["tok"])
    check("TC12", "Applications", "Add owner/author party", "201", s == 201, s)

    # --- other user cannot see it
    s, r = call("GET", f"/rest/v1/applications?id=eq.{tm}&select=id", tok=O["tok"])
    check("TC13", "Security", "Other applicant cannot read someone else's application", "0 rows", r == [], r)

    # --- document upload (private storage) + DB row
    path = f"{A['id']}/{tm}/e2e_id.pdf"
    s, _ = call("POST", f"/storage/v1/object/documents/{path}", tok=A["tok"], raw=b"%PDF-1.4 e2e test", ctype="application/pdf")
    s2, _ = call("POST", "/rest/v1/documents", {"application_id": tm, "uploaded_by": A["id"], "doc_type": "National ID / Passport",
                  "file_name": "e2e_id.pdf", "storage_path": path, "mime_type": "application/pdf", "size_bytes": 17}, tok=A["tok"])
    check("TC14", "Documents", "Upload document to private bucket + record", "200 + 201", s == 200 and s2 == 201, (s, s2))
    s, _ = call("POST", f"/storage/v1/object/documents/{O['id']}x/{tm}/hack.pdf", tok=A["tok"], raw=b"x", ctype="application/pdf")
    check("TC15", "Security", "Upload into another user's folder is blocked", "4xx", s >= 400, s)
    s, _ = call("POST", f"/storage/v1/object/documents/{A['id']}/{tm}/evil.exe", tok=A["tok"], raw=b"MZ", ctype="application/x-msdownload")
    check("TC16", "Security", "Disallowed file type (.exe) rejected", "4xx", s >= 400, s)

    # --- trademark similarity
    s, r = call("POST", "/rest/v1/rpc/similar_marks", {"q": f"SALONE BRANDS {RUN}", "min_sim": 0.3}, tok=O["tok"])
    check("TC17", "Trademark", "Similarity search ignores drafts", "no draft matches", s == 200 and all(x["application_id"] != tm for x in r), len(r) if isinstance(r, list) else r)

    # --- payment: live checkout session via Edge Function
    s, c = call("POST", "/functions/v1/monime-checkout", {"application_id": tm, "return_url": "https://ipsl-oarg.vercel.app"}, tok=A["tok"])
    ok = s == 200 and c.get("checkout_url", "").startswith("https://checkout.monime.io/")
    check("TC18", "Payments", "Create live Monime checkout (fee computed server-side)", "checkout URL, fee=3 (2 classes×1 + 1)", ok and c.get("amount") == 3, c if not ok else {"amount": c["amount"]})
    pay_id = c.get("payment_id")
    s, r = call("POST", "/functions/v1/monime-checkout", {"application_id": tm}, tok=O["tok"])
    check("TC19", "Payments", "Cannot create checkout for someone else's application", "404", s == 404, s)
    s, r = call("POST", "/rest/v1/payments", {"application_id": tm, "payer_id": A["id"], "amount_sle": 1, "method": "monime",
                 "transaction_ref": f"FAKE{RUN}", "status": "verified"}, tok=A["tok"])
    check("TC20", "Security", "Applicant cannot insert a self-'verified' payment", "4xx", s >= 400, s)
    s, r = call("PATCH", f"/rest/v1/payments?id=eq.{pay_id}", {"status": "verified"}, tok=A["tok"])
    s2, r2 = call("GET", f"/rest/v1/payments?id=eq.{pay_id}&select=status", tok=A["tok"])
    check("TC21", "Security", "Applicant cannot mark own payment verified", "still pending", r2[0]["status"] == "pending", r2)
    s, r = call("POST", "/functions/v1/monime-checkout", {"action": "status", "payment_id": pay_id}, tok=A["tok"])
    check("TC22", "Payments", "Status sync with Monime for unpaid session", "pending", s == 200 and r.get("status") == "pending", r)

    # Simulate Monime confirmation (what the webhook/status-sync performs with the server key)
    call("PATCH", f"/rest/v1/payments?id=eq.{pay_id}", {"status": "verified"}, SEC, SEC)
    s, n = call("GET", f"/rest/v1/notifications?user_id=eq.{A['id']}&title=like.Payment*&select=title", tok=A["tok"])
    check("TC23", "Notifications", "Payment confirmation notifies applicant (trigger)", ">=1 notification", bool(n), n)

    # --- submit
    s, _ = call("PATCH", f"/rest/v1/applications?id=eq.{tm}", {"status": "submitted"}, tok=A["tok"])
    s2, a = call("GET", f"/rest/v1/applications?id=eq.{tm}&select=reference_no,status,submitted_at", tok=A["tok"])
    check("TC24", "Workflow", "Submit assigns OARG reference number", "OARG/TM/YYYY/######", a[0]["reference_no"] and a[0]["reference_no"].startswith("OARG/TM/"), a[0]["reference_no"])

    # --- staff stats show revenue
    s, st = call("POST", "/rest/v1/rpc/admin_stats", {}, tok=ADM["tok"])
    check("TC25", "Admin", "Admin dashboard revenue includes verified payment", "revenue >= 3", s == 200 and float(st["revenue"]) >= 3, {"revenue": st.get("revenue"), "pending": st.get("pending")})
    s, pays = call("GET", f"/rest/v1/payments?id=eq.{pay_id}&select=status,amount_sle", tok=ADM["tok"])
    check("TC26", "Admin", "Admin sees payment on Payments page", "1 verified row", pays and pays[0]["status"] == "verified", pays)

    # --- examination workflow
    call("PATCH", f"/rest/v1/applications?id=eq.{tm}", {"status": "under_examination", "examiner_id": E["id"]}, tok=E["tok"])
    call("POST", "/rest/v1/examiner_notes", {"application_id": tm, "author_id": E["id"], "note": "Please upload logo.", "is_internal": False}, tok=E["tok"])
    call("PATCH", f"/rest/v1/applications?id=eq.{tm}", {"status": "info_requested"}, tok=E["tok"])
    s, notes = call("GET", f"/rest/v1/examiner_notes?application_id=eq.{tm}&select=note", tok=A["tok"])
    check("TC27", "Workflow", "Applicant sees examiner's request", "1 public remark", len(notes) == 1, notes)
    s, _ = call("PATCH", f"/rest/v1/applications?id=eq.{tm}", {"status": "submitted"}, tok=A["tok"])
    check("TC28", "Workflow", "Applicant resubmits after info request", "2xx", s < 300, s)
    call("PATCH", f"/rest/v1/applications?id=eq.{tm}", {"status": "under_examination"}, tok=E["tok"])
    call("PATCH", f"/rest/v1/applications?id=eq.{tm}", {"status": "published"}, tok=E["tok"])

    # --- gazette + opposition
    s, g = call("GET", f"/rest/v1/public_gazette?id=eq.{tm}&select=title,opposition_deadline", key=PUB)
    check("TC29", "Gazette", "Published application appears in public gazette", "1 row with deadline", len(g) == 1 and g[0]["opposition_deadline"], g)
    s, op = call("POST", "/rest/v1/oppositions", {"application_id": tm, "opponent_id": O["id"], "grounds": "Prior rights", "statement": "We have used this mark since 2019 in Freetown."}, tok=O["tok"])
    check("TC30", "Gazette", "Third party files opposition", "201", s == 201, s)
    s, _ = call("POST", "/rest/v1/oppositions", {"application_id": tm, "opponent_id": A["id"], "grounds": "x", "statement": "self opposition attempt"}, tok=A["tok"])
    check("TC31", "Security", "Applicant cannot oppose own application", "4xx", s >= 400, s)
    call("PATCH", f"/rest/v1/oppositions?id=eq.{op[0]['id']}", {"status": "dismissed", "decision_note": "No evidence of prior use."}, tok=E["tok"])
    s, n = call("GET", f"/rest/v1/notifications?user_id=eq.{O['id']}&select=title", tok=O["tok"])
    check("TC32", "Notifications", "Opponent notified of decision", ">=1", any("dismissed" in x["title"] for x in n), [x["title"] for x in n])

    # --- grant
    call("PATCH", f"/rest/v1/applications?id=eq.{tm}", {"status": "registered"}, tok=E["tok"])
    s, a = call("GET", f"/rest/v1/applications?id=eq.{tm}&select=status,registration_no,expires_at", tok=A["tok"])
    check("TC33", "Workflow", "Grant assigns registration no. + 10-year expiry", "SL-TM-..., expiry +10y", a[0]["registration_no"] and a[0]["registration_no"].startswith("SL-TM-") and a[0]["expires_at"][:4] == str(time.gmtime().tm_year + 10), a[0])
    s, v = call("GET", f"/rest/v1/public_register?id=eq.{tm}&select=status,registration_no", key=PUB)
    check("TC34", "Verification", "Certificate QR verification (public, no login)", "status=registered", v and v[0]["status"] == "registered", v)
    s, h = call("GET", f"/rest/v1/status_history?application_id=eq.{tm}&select=to_status", tok=A["tok"])
    check("TC35", "Tracking", "Full status history recorded", ">=7 transitions", len(h) >= 7, [x["to_status"] for x in h])
    s, n = call("GET", f"/rest/v1/notifications?user_id=eq.{A['id']}&select=title", tok=A["tok"])
    check("TC36", "Notifications", "Applicant notified at each stage", ">=7", len(n) >= 7, len(n))

    # --- renewal
    s, rc = call("POST", "/functions/v1/monime-checkout", {"application_id": tm, "purpose": "renewal", "return_url": "https://ipsl-oarg.vercel.app"}, tok=A["tok"])
    check("TC37", "Renewals", "Renewal checkout created for registered mark", "checkout URL, renewal fee", s == 200 and rc.get("checkout_url"), rc.get("amount"))
    before = a[0]["expires_at"]
    call("PATCH", f"/rest/v1/payments?id=eq.{rc['payment_id']}", {"status": "verified"}, SEC, SEC)
    s, a2 = call("GET", f"/rest/v1/applications?id=eq.{tm}&select=expires_at", tok=A["tok"])
    check("TC38", "Renewals", "Verified renewal extends protection by 10 years", "expiry +10y", int(a2[0]["expires_at"][:4]) == int(before[:4]) + 10, (before, a2[0]["expires_at"]))

    # --- help desk
    s, t = call("POST", "/rest/v1/support_tickets", {"user_id": A["id"], "subject": "Test", "category": "payment"}, tok=A["tok"])
    call("POST", "/rest/v1/ticket_messages", {"ticket_id": t[0]["id"], "author_id": A["id"], "body": "Hello"}, tok=A["tok"])
    s2, _ = call("POST", "/rest/v1/ticket_messages", {"ticket_id": t[0]["id"], "author_id": ADM["id"], "body": "Hi, resolved."}, tok=ADM["tok"])
    s3, tt = call("GET", f"/rest/v1/support_tickets?id=eq.{t[0]['id']}&select=status,ticket_no", tok=A["tok"])
    check("TC39", "Help desk", "Ticket numbered; staff reply marks it answered", "HD-..., answered", tt[0]["ticket_no"].startswith("HD-") and tt[0]["status"] == "answered", tt)

    # --- audit + suspension
    s, logs = call("GET", f"/rest/v1/audit_logs?record_id=eq.{tm}&select=action", tok=ADM["tok"])
    check("TC40", "Audit", "Every change to the application is audit-logged", ">=8 entries", len(logs) >= 8, len(logs))
    call("PATCH", f"/rest/v1/profiles?id=eq.{O['id']}", {"is_active": False}, tok=ADM["tok"])
    s, _ = call("POST", "/rest/v1/applications", {"applicant_id": O["id"], "ip_type": "copyright", "title": "blocked", "status": "draft"}, tok=O["tok"])
    check("TC41", "Security", "Suspended user cannot file applications", "4xx", s >= 400, s)
    s, _ = call("PATCH", f"/rest/v1/profiles?id=eq.{ADM['id']}", {"role": "applicant"}, tok=ADM["tok"])
    check("TC42", "Security", "Admin cannot remove own admin access", "4xx", s >= 400, s)

    # --- cleanup
    ids = [A["id"], E["id"], O["id"], ADM["id"]]
    for uid in ids:
        call("DELETE", f"/rest/v1/applications?applicant_id=eq.{uid}", None, SEC, SEC)
        call("DELETE", f"/rest/v1/support_tickets?user_id=eq.{uid}", None, SEC, SEC)
    call("DELETE", f"/storage/v1/object/documents/{path}", None, SEC, SEC)
    gone = [call("DELETE", f"/auth/v1/admin/users/{uid}", None, SEC, SEC)[0] for uid in ids]
    print("cleanup: test users deleted:", gone)

    passed = sum(1 for r in results if r[4] == "PASS")
    lines = ["# IP-SL — End-to-end test report", "", f"Run `{RUN}` · {time.strftime('%Y-%m-%d %H:%M UTC', time.gmtime())} · **{passed}/{len(results)} passed**", "",
             "| ID | Area | Test case | Expected result | Actual result | Status |", "|---|---|---|---|---|---|"]
    lines += [f"| {c} | {a} | {d} | {e} | {str(act).replace('|', '/')} | {st} |" for c, a, d, e, st, act in results]
    open(os.path.join(os.path.dirname(__file__), "test_report.md"), "w", encoding="utf8").write("\n".join(lines) + "\n")
    print(f"\n{passed}/{len(results)} passed")
    sys.exit(0 if passed == len(results) else 1)


if __name__ == "__main__":
    main()
