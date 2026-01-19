# Power Automate Integration for Microsoft Forms

This guide explains how to set up Power Automate to automatically send Microsoft Forms registrations to the CRM system.

## Overview

When a user submits a registration through Microsoft Forms, Power Automate will:
1. Capture the form response
2. Parse the data
3. Send it to the CRM API endpoint
4. Create registrations in Supabase for each course+language combination

## Prerequisites

1. Microsoft 365 account with Power Automate access
2. Microsoft Forms with registration questions
3. CRM API endpoint deployed (see deployment section)
4. API key generated in the CRM admin panel

---

## Step 1: Create Microsoft Form

Create a Microsoft Form with the following fields:

| Field | Type | Required | Notes |
|-------|------|----------|-------|
| Email | Email | Yes | User's email address |
| First Name | Text | Yes | |
| Last Name | Text | Yes | |
| Mobile Number | Text | Yes | Include country code |
| Address | Text | Yes | Full address |
| Eircode | Text | Yes | Irish postal code |
| Date of Birth | Date | Yes | |
| English Level | Choice | No | Options: None, A1, A2, B1, B2, C1, C2 |
| Preferred Language | Choice | No | Options: English, Ukrainian, Russian, Arabic |
| Courses | Choice (Multiple) | Yes | Allow multiple selections |

### Courses Field Setup

For the Courses field, create options in this format:
```
SafePass (English)
SafePass (Ukrainian)
SafePass (Arabic)
Manual Handling (English)
Manual Handling (Ukrainian)
...
```

This format allows users to select the same course in different languages.

---

## Step 2: Create Power Automate Flow

### 2.1 Create New Flow

1. Go to [Power Automate](https://make.powerautomate.com/)
2. Click **Create** → **Automated cloud flow**
3. Name it: `MS Forms to CRM Registration`
4. Select trigger: **When a new response is submitted (Microsoft Forms)**
5. Click **Create**

### 2.2 Configure Trigger

1. In the trigger step, select your Microsoft Form from the dropdown
2. This will trigger whenever someone submits the form

### 2.3 Add "Get response details" Action

1. Click **+ New step**
2. Search for **Microsoft Forms**
3. Select **Get response details**
4. Select the same form
5. For Response ID, select the **Response ID** from the trigger

### 2.4 Add "HTTP" Action (Send to CRM)

1. Click **+ New step**
2. Search for **HTTP**
3. Select **HTTP** action
4. Configure:

**Method:** `POST`

**URI:** `https://your-domain.pages.dev/api/registration-webhook`

**Headers:**
```
Content-Type: application/json
X-API-Key: YOUR_API_KEY_HERE
```

**Body:**
```json
{
  "email": "@{outputs('Get_response_details')?['body/email_question_id']}",
  "firstName": "@{outputs('Get_response_details')?['body/firstname_question_id']}",
  "lastName": "@{outputs('Get_response_details')?['body/lastname_question_id']}",
  "mobileNumber": "@{outputs('Get_response_details')?['body/mobile_question_id']}",
  "address": "@{outputs('Get_response_details')?['body/address_question_id']}",
  "eircode": "@{outputs('Get_response_details')?['body/eircode_question_id']}",
  "dateOfBirth": "@{outputs('Get_response_details')?['body/dob_question_id']}",
  "englishLevel": "@{outputs('Get_response_details')?['body/english_question_id']}",
  "preferredLanguage": "@{outputs('Get_response_details')?['body/language_question_id']}",
  "courses": "@{outputs('Get_response_details')?['body/courses_question_id']}",
  "responseId": "@{triggerOutputs()?['body/resourceData/responseId']}",
  "submittedAt": "@{utcNow()}"
}
```

> **Note:** Replace the question IDs with your actual form field IDs. You can find these by:
> 1. Running the flow once with test data
> 2. Looking at the "Get response details" output
> 3. Finding the field names (like `r1234567890`)

### 2.5 Add Error Handling (Optional but Recommended)

1. Add a **Parallel branch** after the HTTP action
2. Add a **Condition** to check if Status Code = 200
3. If No, add **Send an email** notification to admin

### Complete Flow Diagram

```
┌─────────────────────────────────────┐
│ When a new response is submitted    │
│ (Microsoft Forms)                   │
└────────────────┬────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────┐
│ Get response details                │
│ (Microsoft Forms)                   │
└────────────────┬────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────┐
│ HTTP POST to CRM API                │
│ /api/registration-webhook           │
└────────────────┬────────────────────┘
                 │
        ┌────────┴────────┐
        │                 │
   Success            Failure
        │                 │
        ▼                 ▼
   (Done)          Send email alert
```

---

## Step 3: Generate API Key

1. Log in to the CRM admin panel
2. Go to **Settings** → **API Keys**
3. Click **Generate New Key**
4. Copy the key (it will only be shown once!)
5. Use this key in the Power Automate HTTP action header

---

## Step 4: Deploy the API Endpoint

### Cloudflare Pages Deployment

The webhook endpoint is a Cloudflare Pages Function. It's automatically deployed when you push to your repository.

1. Ensure `functions/api/registration-webhook.ts` exists
2. Set environment variables in Cloudflare Pages dashboard:
   - `SUPABASE_URL` - Your Supabase project URL
   - `SUPABASE_SERVICE_KEY` - Your Supabase service role key (not the anon key!)

### Supabase Setup

Run the migration script to create necessary tables:

```sql
-- Run this in Supabase SQL Editor
-- File: crm-migration-ms-forms.sql
```

This creates:
- `external_registrations` table for MS Forms users
- `api_keys` table for webhook authentication
- Functions for combined student queries

---

## Step 5: Test the Integration

### Manual Test

1. Send a test POST request using curl or Postman:

```bash
curl -X POST https://your-domain.pages.dev/api/registration-webhook \
  -H "Content-Type: application/json" \
  -H "X-API-Key: YOUR_API_KEY" \
  -d '{
    "email": "test@example.com",
    "firstName": "Test",
    "lastName": "User",
    "mobileNumber": "+353123456789",
    "courses": "SafePass (English);SafePass (Ukrainian)"
  }'
```

Expected response:
```json
{
  "success": true,
  "message": "Successfully created 2 registration(s)",
  "email": "test@example.com",
  "coursesProcessed": 2,
  "results": [
    {"courseId": "safepass", "language": "English", "registrationId": "uuid..."},
    {"courseId": "safepass", "language": "Ukrainian", "registrationId": "uuid..."}
  ]
}
```

### Flow Test

1. Submit a test response through Microsoft Forms
2. Check Power Automate run history
3. Verify registrations appear in CRM admin panel

---

## Course Language Parsing

The API automatically parses course selections with languages:

| Input | Parsed As |
|-------|-----------|
| `SafePass (English)` | Course: safepass, Language: English |
| `SafePass (Ukrainian)` | Course: safepass, Language: Ukrainian |
| `Manual Handling` | Course: manual-handling, Language: English (default) |
| `SafePass (English);SafePass (Arabic)` | Two separate registrations |

### Delimiter

Multiple courses are separated by semicolons (`;`)

### Course ID Generation

Course names are converted to IDs:
- Lowercase
- Spaces → hyphens
- Special characters removed

Example: `Manual Handling & Safety` → `manual-handling-safety`

---

## Troubleshooting

### Common Issues

1. **401 Unauthorized**
   - Check API key is correct
   - Ensure key is active and not expired
   - Verify header name is `X-API-Key`

2. **400 Bad Request**
   - Email is required
   - At least one course must be selected
   - Check JSON format

3. **500 Internal Server Error**
   - Check Supabase environment variables
   - Verify service role key has correct permissions
   - Check Cloudflare Pages logs

### Viewing Logs

- **Cloudflare Pages**: Dashboard → Your project → Functions → View logs
- **Power Automate**: My flows → Your flow → Run history

---

## Security Considerations

1. **API Key Rotation**: Rotate API keys periodically
2. **HTTPS Only**: Always use HTTPS for the webhook
3. **Service Role Key**: Keep Supabase service key secret
4. **Rate Limiting**: Consider adding rate limiting if needed

---

## Support

For issues:
1. Check Power Automate run history for errors
2. Review Cloudflare Pages function logs
3. Verify database tables exist in Supabase
4. Test API endpoint manually with curl

---

## Quick Reference

| Item | Value |
|------|-------|
| API Endpoint | `https://your-domain.pages.dev/api/registration-webhook` |
| HTTP Method | POST |
| Content-Type | application/json |
| Auth Header | X-API-Key |
| Course Delimiter | `;` (semicolon) |
| Language Format | `Course Name (Language)` |
