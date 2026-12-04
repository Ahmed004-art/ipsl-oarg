# IP-SL — End-to-end test report

Run `edd685` · 2026-12-04 21:15 UTC · **42/42 passed**

| ID | Area | Test case | Expected result | Actual result | Status |
|---|---|---|---|---|---|
| TC01 | Auth | Sign-in returns session for confirmed user | JWT issued | token ok | PASS |
| TC02 | Auth | Profile auto-created on sign-up (trigger) | 1 profile, role=applicant | [{'role': 'applicant', 'full_name': 'E2E Applicant edd685'}] | PASS |
| TC03 | Security | Applicant cannot self-promote to admin | role unchanged | {'code': 'P0001', 'details': None, 'hint': None, 'message': 'Only administrators can change roles'} | PASS |
| TC04 | Security | Applicant cannot read audit logs | 0 rows | [] | PASS |
| TC05 | Security | Applicant cannot call admin statistics | forbidden error | 400 | PASS |
| TC06 | Applications | Create copyright draft with details | 201 + 201 | (201, 201) | PASS |
| TC07 | Applications | Create patent draft with details | 201 + 201 | (201, 201) | PASS |
| TC08 | Applications | Create industrial_design draft with details | 201 + 201 | (201, 201) | PASS |
| TC09 | Applications | Create software draft with details | 201 + 201 | (201, 201) | PASS |
| TC10 | Applications | Create business_name draft with details | 201 + 201 | (201, 201) | PASS |
| TC11 | Applications | Create trademark draft with details | 201 + 201 | (201, 201) | PASS |
| TC12 | Applications | Add owner/author party | 201 | 201 | PASS |
| TC13 | Security | Other applicant cannot read someone else's application | 0 rows | [] | PASS |
| TC14 | Documents | Upload document to private bucket + record | 200 + 201 | (200, 201) | PASS |
| TC15 | Security | Upload into another user's folder is blocked | 4xx | 400 | PASS |
| TC16 | Security | Disallowed file type (.exe) rejected | 4xx | 400 | PASS |
| TC17 | Trademark | Similarity search ignores drafts | no draft matches | 0 | PASS |
| TC18 | Payments | Create live Monime checkout (fee computed server-side) | checkout URL, fee=3 (2 classes×1 + 1) | {'amount': 3} | PASS |
| TC19 | Payments | Cannot create checkout for someone else's application | 404 | 404 | PASS |
| TC20 | Security | Applicant cannot insert a self-'verified' payment | 4xx | 403 | PASS |
| TC21 | Security | Applicant cannot mark own payment verified | still pending | [{'status': 'pending'}] | PASS |
| TC22 | Payments | Status sync with Monime for unpaid session | pending | {'status': 'pending'} | PASS |
| TC23 | Notifications | Payment confirmation notifies applicant (trigger) | >=1 notification | [{'title': 'Payment confirmed – IPSL-MX9HEWK0'}] | PASS |
| TC24 | Workflow | Submit assigns OARG reference number | OARG/TM/YYYY/###### | OARG/TM/2026/001002 | PASS |
| TC25 | Admin | Admin dashboard revenue includes verified payment | revenue >= 3 | {'revenue': 3.0, 'pending': 1} | PASS |
| TC26 | Admin | Admin sees payment on Payments page | 1 verified row | [{'status': 'verified', 'amount_sle': 3.0}] | PASS |
| TC27 | Workflow | Applicant sees examiner's request | 1 public remark | [{'note': 'Please upload logo.'}] | PASS |
| TC28 | Workflow | Applicant resubmits after info request | 2xx | 200 | PASS |
| TC29 | Gazette | Published application appears in public gazette | 1 row with deadline | [{'title': 'E2E trademark edd685', 'opposition_deadline': '2027-02-02T21:14:43.603821+00:00'}] | PASS |
| TC30 | Gazette | Third party files opposition | 201 | 201 | PASS |
| TC31 | Security | Applicant cannot oppose own application | 4xx | 403 | PASS |
| TC32 | Notifications | Opponent notified of decision | >=1 | ['Opposition dismissed – E2E trademark edd685'] | PASS |
| TC33 | Workflow | Grant assigns registration no. + 10-year expiry | SL-TM-..., expiry +10y | {'status': 'registered', 'registration_no': 'SL-TM-2026-562603', 'expires_at': '2036-12-04'} | PASS |
| TC34 | Verification | Certificate QR verification (public, no login) | status=registered | [{'status': 'registered', 'registration_no': 'SL-TM-2026-562603'}] | PASS |
| TC35 | Tracking | Full status history recorded | >=7 transitions | ['draft', 'submitted', 'under_examination', 'info_requested', 'submitted', 'under_examination', 'published', 'registered'] | PASS |
| TC36 | Notifications | Applicant notified at each stage | >=7 | 10 | PASS |
| TC37 | Renewals | Renewal checkout created for registered mark | checkout URL, renewal fee | 1 | PASS |
| TC38 | Renewals | Verified renewal extends protection by 10 years | expiry +10y | ('2036-12-04', '2046-12-04') | PASS |
| TC39 | Help desk | Ticket numbered; staff reply marks it answered | HD-..., answered | [{'status': 'answered', 'ticket_no': 'HD-2612-1001'}] | PASS |
| TC40 | Audit | Every change to the application is audit-logged | >=8 entries | 9 | PASS |
| TC41 | Security | Suspended user cannot file applications | 4xx | 403 | PASS |
| TC42 | Security | Admin cannot remove own admin access | 4xx | 400 | PASS |
