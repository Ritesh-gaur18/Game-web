# FriendVerse V2 — Backend setup (Hindi)

## इस ZIP में क्या है?
- V1 का responsive frontend
- `config.example.js`: Supabase URL/key का template
- `auth.js`: Supabase JS v2 client bootstrap और auth starter calls
- `supabase_schema.sql`: शुरुआती PostgreSQL tables और Row Level Security policies

## Setup के चरण
1. https://supabase.com पर account बनाएं और New project चुनें।
2. Project बनने के बाद Project URL और publishable/anon key को Project Settings → API से लें।
3. `config.example.js` की copy बनाकर उसका नाम `config.js` रखें। उसमें URL और publishable/anon key डालें।
4. `index.html` में `config.js` को `auth.js` से पहले load करें। `auth.js` module है; इसे जोड़ने के लिए नीचे दिया script tag लगाएं:
   `<script src="config.js"></script><script type="module" src="auth.js"></script>`
5. Supabase → SQL Editor में `supabase_schema.sql` चलाएं।
6. Authentication → URL Configuration में अपनी deployed website का Site URL और redirect URLs जोड़ें।
7. Storage में private buckets बनाएं: `chat-media`, `snaps`, `avatars`, `audio`. हर bucket के लिए ownership/participant आधारित Storage policies बनाएं; public bucket न बनाएं।
8. Dashboard → Database → Replication/Realtime में `messages` और `game_rooms` को Realtime publication में enable करें।
9. GitHub repository में files upload करें और Settings → Pages से deploy करें। `config.js` को repository में commit करने से पहले समझें कि उसमें केवल browser-safe publishable key ही हो; service role key कभी नहीं।
10. दो अलग test accounts से login करके policies, friend requests, private messages और storage access test करें।

## Production सुरक्षा — जरूरी
- Frontend में Supabase `service_role` key कभी न रखें।
- RLS हर table पर लागू करें और two-account tests करें।
- Two-view snaps: browser counter सुरक्षित नहीं है। Edge Function/сервер-side transaction में row lock के साथ view count increment करें; दूसरी view के बाद storage object delete करें। Expiry cleanup scheduled server job से करें।
- Photo/audio upload में file size, MIME type, rate limit और abuse reporting जोड़ें।
- Chat/game realtime events में server-side membership validation रखें।
- Public registration के साथ email verification, CAPTCHA/rate limiting और report/block tools जोड़ें।
- Spotify/YouTube tracks के लिए link/embed का उपयोग करें और provider की terms का पालन करें। User-uploaded audio के लिए केवल ऐसा content रखें जिसके rights user के पास हों।

## अभी क्या live नहीं है?
यह starter schema और auth connection scaffold है, पूर्ण production backend नहीं। Existing V1 chat/game/snaps UI अभी Supabase tables से पूरी तरह wired नहीं है। Real-time chat, account UI, friend requests, multiplayer game state और secure snap Edge Function को अगले implementation steps में जोड़ना होगा।
