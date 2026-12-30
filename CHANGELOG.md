# Xal's AltiExpress - Changelog

## 1.2.5 - December 30, 2026

Tired of mailing your spare gold by hand? Tell AltiExpress how much each character keeps and it sends the rest to your banker. Thank you for being part of the Xal family.

### 🆕 New

- **Spare gold to your bank:** in Bank mode, gold above the amount you keep goes to your bank character. It asks before it sends. Turn it on in the settings.

## 1.2.4 - December 29, 2026

Got a nice piece of armor in your bags that one of your alts could use? AltiExpress now spots it and offers to send it to them. Thank you for being part of the Xal family.

### 🆕 New

- **Gear upgrades:** in Auto, armor that beats what one of your characters is wearing is offered to them. Log onto each character once so their gear is noted. Armor and cloaks only, and you can turn it off in the settings.

## 1.2.2 - December 25, 2026

A little one for you today: AltiExpress now gives you a heads-up when mail on one of your characters is about to run out, so nothing quietly disappears on you. I also tidied something up on the Retail side. Thank you for being part of the Xal family.

### 🆕 New

- **Mail running out warning:** after you log in, chat tells you which characters have mail about to run out. Choose 1, 3 or 7 days in the settings, or turn it off.

### 🔧 Fixed

- On Retail, items that only share a name with Forever's scrolls are no longer sent to your Mages.

## 1.2.1 - December 23, 2026

The mail panel was still crashing on me after 1.2.0, so this one is all about that. It was tripping over its own text while working out how much room to give it, and that part now uses the font the text was made with. Thank you for being part of the Xal family.

### 🔧 Fixed

- Fixed a font error that could keep the mail panel from opening.

## 1.2.0 - December 16, 2026

I was on my hunter and realized I never want my arrows going in the mail, but I still want to be able to send them from someone else. So now every character has its own do-not-send list. This one also fixes the mail panel not opening after 1.1.0. Sorry about that one. Thank you for being part of the Xal family.

### 🆕 New

- **Do not send, per character:** each character has its own list of items it never mails. Add them in the settings or with Shift + right-click at the mailbox.

### 🔧 Fixed

- The mail panel opens again.

## 1.1.0 - December 15, 2026

---

I was out questing with a bag full of crafting stuff I didn't need, and I wanted all of it gone to my banker in a few clicks, so there's now a Bank mode: tick what you want to keep and everything else goes. While I was in there I fixed a few things that bugged me. Materials used to wait until a crafter had the skill for them, but I can level that skill in an hour and I don't want to come back and change things, so they just go now. Those odd "Scroll: WUBBA WUBBA" scrolls now go to your Mages, and picking a single item is a list of what's in your bags instead of fiddling with your cursor. Thank you for being part of the Xal family.

### 🆕 New
- **Bank mode:** a third choice next to One character and Auto. Pick your bank character, tick what stays in your bags, and everything else you can mail goes to the bank, 12 items to a letter, with the same preview and one click per letter.
- **Scrolls for Mages:** the untranslated "Scroll: ..." scrolls and the Scroll of Comprehension go to your Mage characters in Auto. If you have more than one Mage, you click which one.
- **Single items:** pick an item from a list of what's in your bags, with a search box, instead of holding it on your cursor.
- `/xae mode` now cycles through One character, Auto and Bank.

### 🔧 Fixed
- **Materials aren't held back:** a material goes to your picked crafter whatever their skill level, so silk cloth reaches a tailor who is a few points short.
- **Late items:** items the game hadn't finished loading were missed; the bags are now read again when their names arrive.
- **Overlapping text:** a long profession title, the lines under the items and the status line no longer sit on top of the buttons and the Gold row.

## 1.0.0 - December 14, 2026

---

I got tired of standing at the mailbox sorting herbs, ore and leftovers out for my alts by hand, so now an owl does it. It shows you the next letter before it goes, one click sends it, and when everything is headed to the same character it goes in one letter, because postage isn't free. The owl is for my grandma, who loved them. It's brand new and built for WoW: Forever, so if something doesn't behave, tell me and I'll sort it out. Thank you for being part of the Xal family.

### 🆕 New
- **The mailbox panel:** sits on the edge of whichever mail window you are using, the game's own or TradeSkillMaster's, and shows the next letter before it goes.
- **One character or Auto:** pick one character and tick what to send, or let Auto work out every letter for you.
- **One letter per character:** in Auto, everything that can only go to one character is combined, up to the 12 items a letter holds.
- **You choose when it matters:** if more than one of your characters can take something, you click who gets it, and if the character you're playing can use it, you can keep it all.
- **Skill checked:** materials are only offered to crafters with the skill to use them.
- **Where things go:** herbs, ore and stone (gems go with them), cloth, leather, enchanting (green gear goes with it) and cooking. Part stacks can stay behind.
- **Recipes:** a recipe goes to a character who has that profession and doesn't know it yet, or to your bank character if nobody needs it.
- **Single items:** give any one item its own place, or shift + right-click to never send it.
- **Your alts:** listed with their level, professions and class color, and you can remove the ones you no longer use.
- **Gold:** add gold to a letter; it asks first. Never cash on delivery, never soulbound or quest items.
- A minimap button and a settings window.
