# YARDFLOW setup (GitHub Pages + Supabase)
This repository now contains the marketplace front end and database schema.

## 1. Create a Supabase project
Use an adult-managed account for the hosting/database/payment provider accounts. Create a project at https://supabase.com. In Project Settings → API copy the Project URL and anon/public key.

## 2. Connect the site
Edit config.js in GitHub and fill in supabaseUrl and supabaseAnonKey. These two values are designed to be public in browser apps. NEVER paste a service_role key, database password, or secret key into config.js or a public repository.

## 3. Create the database
Open Supabase → SQL Editor → New query. Paste all of schema.sql and run it. This creates profiles, seller applications, products, saved products, orders, order items, authentication profile trigger, and row-level security policies.

## 4. Make your account admin
Register your own account on the website, then in Supabase Authentication → Users find your user UUID. In SQL Editor run:
update public.profiles set role='admin' where id='YOUR-AUTH-USER-UUID';
Replace the placeholder with your own UUID. Never promote an unknown user. Admin tools then appear after logging in again.

## 5. How approvals work
Customers register and log in. They submit seller applications. Admin approves sellers. Approved sellers can upload products; products start pending until admin approves them. Customers can save products and place orders. Orders are records only; this build does not collect payments.

## Important before launch
- Use an adult to manage Supabase, GitHub, domains and any financial accounts.
- This version does not yet include payment processing, delivery integrations, image storage upload, email notification workflows, fraud tooling, tax/accounting setup, or production customer support.
- The cart is held in the current browser session. Orders are stored in Supabase after successful checkout.
- Review privacy policy, terms, seller rules, data retention and Jamaica consumer/business requirements before accepting public customers.
- Test using dummy accounts and sample listings first. Do not use real customer payment data.
