# RescueRecipe — 3-Minute Live Demo Script

**App Overview**: RescueRecipe is an offline-first, voice-first AI food rescue application built with Clean Architecture, Flutter BLoC, and Google Gemini API integration.

---

### Step 1: Launch & Voice Input (Tamil / Hindi / English / Mixed)
1. **Launch App**: Observe the animated VoiceOrb and wordmark splash screen transitioning seamlessly to the Home Page.
2. **Greet & Overview**: See the compact wave hero showing greeting by display name, tagline, and the 2x2 kitchen overview stats grid (*Total, Expiring soon, Expired, Recipes available*).
3. **Tap Voice Orb**:
   - Speak in Tamil: `"rendu thakkali, konjam palak, oru vengayam irukku"`
   - Or speak in Hindi: `"do tamatar, thoda palak aur ek pyaaz hai"`
   - Or speak in English: `"two tomatoes, spinach, and one onion"`
4. **Instant Voice Confirmation**:
   - The editable confirmation list opens with recognized canonical names (*tomato, spinach, onion*), parsed quantities, and default units (`pcs`, `g`).
   - Tap **"Confirm and Save"** to add directly into the Kitchen inventory.

---

### Step 2: Kitchen & Expiry Tracking
1. **Navigate to Kitchen Tab**:
   - See the **Priority Bar** summary card showing at-risk item proportion.
   - Use the storage tabs (*All, Fridge, Freezer, Pantry*) and category filter chips (*Vegetables, Dairy, etc.*).
2. **Switch to Expiry View**:
   - Tap the top segmented control **"Expiry"** to view structured buckets: *Expired, Expiring Today, Tomorrow, This Week, Fresh/Later*.
   - Tap any item to open the **Ingredient Details Sheet**:
     - View photo/emoji, expiry days, storage location.
     - Try the **Partial Stock Deduction** stepper (*"Use 2 of 3 -> 1 left"*).
     - Tap **"Find Recipes with this item"** to jump directly to the Rescue Plan.

---

### Step 3: Today's Rescue Mission & Cooking Mode in Tanglish
1. **Navigate to Recipes Tab ("Rescue")**:
   - Notice the **"Today's Rescue Mission"** hero card featuring the top expiring ingredients.
   - Tap on the hero recipe card to view the **Recipe Detail Page**:
     - Check the **Rescue Score breakdown** (Coverage, Availability, Speed, Preferences).
     - Scale portions up or down using the **Servings Stepper**; note how exact measurement chips inside the steps update dynamically (*e.g. "tomato 2 pcs"*, *"oil 1 tbsp"*).
     - For any missing item, tap **"Add to shopping list"** or **"Swap item"** for substitution advice.
2. **Start Cooking Guide**:
   - Tap **"Start Cooking"**.
   - With Guide Language set to **Tanglish** (or Tamil/Hindi), hear and view bilingual guidance with localized action buttons (`அடுத்து`, `பின்னால்`, `முடிக்க` / `Next`, `Back`, `Finish`).
   - Voice commands: say `"next"` or `"aduthu"` to advance hands-free.

---

### Step 4: Insights & Data Privacy
1. **Navigate to Insights Tab**:
   - Review 2x2 equal-height stats grid: *Rescued Items, Items Used, Discarded, Money Saved*.
   - View the **28-Day Streak Calendar** formatted in a clean 7x4 grid with Mon–Sun headers.
   - Tap **Share Summary** to generate and share a clean PNG summary card.
2. **Open Profile**:
   - View Profile Completion progress bar and 10 modular settings sub-pages.
   - Under **Data and Privacy**, tap **"Export Kitchen Data (JSON)"** to verify complete local data portability.

---

### Known Limitations
- **Camera/Vision Scan**: Requires an active `GEMINI_API_KEY` provided via `--dart-define-from-file=env.json` and working internet connection. In offline environments or test mode, a fallback recognition list is provided.
- **Pexels Dish Photos**: Pexels requires `PEXELS_API_KEY`. Without it, high-quality dish imagery falls back to Wikipedia REST food thumbnails and TheMealDB API, followed by smart DishArt.
- **Local-First Architecture**: RescueRecipe stores all inventory, recipe history, and settings purely on-device in Hive with zero third-party user trackers.
