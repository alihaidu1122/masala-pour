# Dadi's Kitchen: Gemini prompts (first release)

## How to use this
- Use the **same Gemini chat** as the first 4 pictures.
- **Attach the picture named in "Attach"** to each prompt, so the style stays the same.
- Download every picture at the **largest size** Gemini offers. Put them in `generatedimages/` using the file names below.
- If a picture doesn't match Moti or the kitchen, generate it again before sending.
- **Blue background**: I cut these out. Keep the blue flat and plain, with no shadow on it.

Paste this **style line** at the end of every prompt that doesn't already say it:

> Soft painted 2D illustration, same style as the attached picture, gentle warm light from the top-left, clean soft brown outline, warm cosy colours.

---

## A. Background (1 picture): redo it larger

**A1 `kitchen_bg_hd`** (attach: the current kitchen picture)
```
Recreate this exact kitchen at the highest resolution possible, tall portrait 9:16. Keep everything the same, but add about 10% more wall and floor on the left and right edges, so nothing important touches the sides. Keep the empty floor corner in the lower-left and the simple lower third. No people, no animals, no text.
```

## B. Moti's other poses (6 pictures)
Attach the Moti reference sheet to each one. Each prompt starts with:
"Using the attached reference sheet, draw the SAME kitten Moti, identical colours, markings, collar and art style. One kitten, centred, full body, square image. Solid flat plain blue background (#3A6EA5), no floor, no ground shadow, no text."
Then add the pose:

| File name | Pose to add |
|---|---|
| `moti_blink` | Exactly the same pose as the attached idle picture (attach it too), but with his eyes gently closed in a relaxed blink. |
| `moti_curious` | Sitting, head tilted to the right, ears up and forward, big curious eyes looking slightly up. |
| `moti_eat1` | Crouched low, head down towards the floor as if eating from a small bowl (don't draw the bowl), eyes closed happily. |
| `moti_eat2` | Same crouched eating pose, head slightly raised, little pink tongue licking his lips. |
| `moti_sleep` | Curled up in a ball asleep, tail wrapped around his nose, peaceful face. |
| `moti_window` | Sitting seen from behind at three-quarters, looking up and to the left, tail curled, calm and cheerful (not sad). |

## C. Dadi (4 pictures)
**C1 `dadi_ref`** (attach: the kitchen picture)
```
Character reference of Dadi, a kind Pakistani grandmother in her 70s for a cosy mobile game. Half-body portrait, warm smile, soft wrinkles, round gold-rimmed glasses, silver hair in a bun, a soft dupatta in deep purple with a gold border over her head and shoulders, a simple cream kameez. Same painted style as the attached kitchen. Solid flat plain blue background (#3A6EA5), no text.
```
For the other three, attach `dadi_ref` and start with "Using the attached reference, draw the SAME Dadi, identical face, clothes and style. Half-body, solid flat plain blue background (#3A6EA5), no text." Then add:

| File name | Expression or pose |
|---|---|
| `dadi_laugh` | Laughing proudly, eyes crinkled, one hand near her chest. |
| `dadi_remember` | A soft, thoughtful smile, looking slightly away as if remembering something happy. |
| `dadi_cook` | Side-on, stirring a big copper pot with a wooden spoon (pot included), steam rising. |

## D. Ingredient icons (3 sheets, I split them)
Each sheet: attach the kitchen picture.
```
A row of [N] separate food ingredient icons for a mobile game, evenly spaced with clear gaps, each one centred in its own equal square area, same size, no overlap. Soft painted style matching the attached kitchen, chunky readable shapes, gentle shading. Solid flat plain blue background (#3A6EA5), no labels, no text. Icons, left to right: [LIST].
```
- **D1 `icons_paratha`**, N=4: a sack of wheat flour (atta); three potatoes; green chillies with fresh coriander leaves; a small clay pot of golden desi ghee.
- **D2 `icons_kheer`**, N=4: a bowl of white rice; a brass jug of milk; a bowl of sugar; green cardamom pods with chopped pistachios.
- **D3 `icons_biryani`**, N=5: long-grain basmati rice in a bowl; crispy golden fried onions; a clay bowl of white yogurt; raw chicken pieces on a small plate; a small dish of red biryani masala powder with saffron threads.

## E. Finished dishes (3 pictures)
Attach the kitchen picture. "A single [DISH], beautifully presented, three-quarter top view, centred. Soft painted style matching the attached kitchen, appetising and warm, a little steam. Solid flat plain blue background (#3A6EA5), no text."
- `dish_paratha`: a stack of golden aloo parathas on a brass plate with a small dollop of butter.
- `dish_kheer`: kheer in a clay bowl, topped with pistachios and almonds.
- `dish_biryani`: chicken biryani on a large copper platter, with saffron-coloured rice, fried onions and mint.

## F. Moti's treats (1 sheet, I split it)
Attach the Moti reference sheet. "Three separate cat treats in a row with clear gaps, same size, cute painted style: a small bone-shaped cat biscuit; a small saucer of cat milk; a little bowl of plain boiled chicken pieces. Solid flat plain blue background (#3A6EA5), no text." File: `treats`.

## G. Room props (6 pictures)
Attach the kitchen picture to each one. Ask for the **same perspective as the floor in the attached kitchen**. Solid flat plain blue background (#3A6EA5), no text.
- `prop_mat`: a small plain worn woven floor mat, seen from the same angle as the kitchen floor.
- `prop_cushion`: a round, soft cat cushion in deep purple with gold piping, same floor angle.
- `prop_yarn`: a ball of saffron-orange yarn with a loose strand.
- `prop_window_seat`: a low wooden window seat with a soft purple cushion and cream curtains with gold tassels, sized to sit under the arched window in the attached kitchen.
- `prop_lantern`: a small brass lantern with a warm candle glow.
- `prop_cat_house`: a small wooden cat house with a rounded arched doorway, a tiny roof, and the name "MOTI" painted above the door in gold. (Only this one has text.)

## H. Meal and icon (2 pictures)
- **H1 `dining_scene`** (attach the kitchen picture), portrait 9:16: "A cosy family dastarkhwan (floor dining cloth) laid on the same terracotta floor in the same evening light: an embroidered cloth with empty brass plates, glasses of water and a space in the middle for a dish. No people, no food, no text."
- **H2 `kitchen_icon`** (attach Moti's reference sheet): "A round app-style game button icon: Moti the kitten peeking over the rim of a copper cooking pot, warm glow, purple and gold rim. Square, centred, solid flat plain blue background (#3A6EA5), no text."

---
**Total:** about 25 generations: 1 + 6 + 4 + 3 + 3 + 1 + 6 + 2.
