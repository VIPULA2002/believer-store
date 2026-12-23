# BELIEVER online store

Files:

| File | Mokakda |
|---|---|
| `index.html` | Customersla balana shop eka (products, bag, checkout) |
| `admin.html` | Oyage admin panel eka (orders, products, settings) |
| `config.js` | Supabase keys dana thena |
| `supabase-setup.sql` | Database eka hadana script eka |
| `js/runway.js` | Home page runway eka (looks 5). Model photos, look names, badu list eka me file eken maru karanna |
| `sample-products.sql` | Oyage photos ekka products 10 database ekata danna (optional) |
| `js/`, `css/`, `assets/` | Code, styles, logo, product photos (`assets/products/`) |

`config.js` eke keys nathnam site eka **demo mode** eken wada karanawa. Ethakota data save wenne browser ekema witharai.

---

## 1. Supabase setup (free)

1. https://supabase.com eke account ekak hadanna. **New project** ekak hadanna (Region: *Southeast Asia (Singapore)*).
2. Left menu eken **SQL Editor** → **New query** open karanna. `supabase-setup.sql` file eke thiyena okkoma paste karala **Run** karanna.
3. **Authentication → Users → Add user → Create new user** walata gihin oyage email ekai strong password ekai danna. **Auto Confirm User** tick karanna.
4. Aye **SQL Editor** ekata gihin, oyage email eka dala me line eka run karanna:
   ```sql
   insert into public.admins (user_id) select id from auth.users where email = 'oyage@email.com';
   ```
5. **Authentication → Sign In / Providers** walata gihin **Allow new users to sign up** OFF karanna. Ethakota wena kenekta account hadanna ba.
6. (Optional) Oyage photos 23 ekai products 10 ekai dan thiyena widihatama shop eke pennanna one nam, **SQL Editor** eke `sample-products.sql` eka run karanna. Mila placeholder ewa. Admin panel eken hariyata maru karanna.
7. **Project Settings → API** (nathnam **Data API**) eken **Project URL** ekai **anon public** key ekai copy karala `config.js` file ekata danna.
   ⚠️ `service_role` key eka kawadawath website ekata dannepa.

## 2. Website eka online danna (free)

**Netlify (lesima widiha):**
1. https://app.netlify.com/drop open karanna.
2. Mulu `believer-shop` folder ekama drag & drop karanna.
3. `something.netlify.app` wage link ekak labenawa. Passe *Domain settings* eken `believer.lk` wage domain ekak connect karanna puluwan.

(Vercel, Cloudflare Pages wage ewath hari.)

## 3. Admin panel eka use karana widiha

`oyage-site-link/admin.html` open karala sign in wenna.

- **Settings:** phone number, WhatsApp, email, address, bank details, delivery fee danna. Me tika shop eke footer ekeyi checkout ekeyi pennanawa.
- **Products → + Add product:** photos (godak danna puluwan, mulinma thiyena eka cover photo eka), nama, category, mila, sizes (S, M, L…), colours (Black, White…), photo eke pennana badge eka (New, Few left…), description. Colour eke nama photo file namata (e.g. `tee-black.jpg`) thiyenawa nam, customer colour eka select karama e photo ekata maru wenawa. *Show on store* off kaloth product eka hide wenawa. *Sold out* dammoth order karanna ba.
- **Orders:** aluth orders mulinma pennanawa. Order eka click karama customer details, items, WhatsApp link eka penawa. Status eka *New → Confirmed → Shipped → Delivered* widihata maru karanna. Bank transfer order ekaka slip eka balala **Payment** eka *Paid* karanna.

## Order eka wada karana widiha

1. Customer product ekak thoragena, size eka select karala bag ekata danawa.
2. Checkout ekedi nama, phone, address, city dala **Cash on delivery** hari **Bank transfer** hari select karanawa.
3. Order number ekak labenawa (`BLV-1001`…). Mila server eken aye check karana nisa browser eken maru karanna ba.
4. Bank transfer nam bank details pennanawa. Customerta site eken slip eka upload karanna puluwan (footer eke *Upload a bank slip* link eken passe unath puluwan).

## Danagena inna one de

- Supabase free project ekak sathiyak withara nokara thibboth pause wenawa. Dashboard eken aye **Restore** karanna puluwan. Shop eka hondata yanawa nam Pro plan eka hoda.
- Aluth order ekak awama email/SMS notification yanne nehe. Admin panel eka check karanna one. (Passe add karanna puluwan.)
- Card payments (PayHere) passe add karanna one nam `place_order` flow ekata payment step ekak ekathu karanna puluwan.

## Home page runway eka maru karana widiha

`js/runway.js` eke look 5 thiyenawa. Look ekakata:
- `img`: background ain karapu model photo eka (`assets/runway/` folder eke, .webp/.png)
- `title`: look eke nama
- `h`: model eka kochchara usa da (1 = full height, idagena inna pose ekakata 0.75 wage)
- `items`: e model andagena inna products (shop eke **hariyatama** thiyena nama) saha colour eka
- `pair`: (optional) shop column eke yojana karanna one anith products
- `line`: look eka gena podi text ekak
