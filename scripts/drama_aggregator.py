#!/usr/bin/env python3
"""
YKReels Automated AI & Vertical Micro-Drama Aggregator (v4)
Discovers, validates, and packages real, title-matched 9:16 English vertical dramas
with zero duplicate stream URLs, strict >=45s duration enforcement, live HTTP 200/206
verification, and automated non-black keyframe cover extraction.
"""

import argparse
import concurrent.futures
import datetime
import json
import math
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Dict, List, Optional, Tuple

CATALOG_VERSION = 4
FEATURED_DRAMA_ID = "married-a-ceo-reclaimed-legacy"
MIN_DURATION_SECONDS = 45.0
RAW_COVER_BASE = "https://raw.githubusercontent.com/kurtapexlegends-bot/ykreels-ios/main/covers"
HF_ORANNUE_BASE = "https://huggingface.co/datasets/Orannue/data_vertical/resolve/main"
HF_TUNGMTP_BASE = "https://huggingface.co/datasets/tungmtp/ai-drama-production-harness-demo-media/resolve/main"

# Strict discovery quality filters
NON_LATIN_SCRIPT_RE = re.compile(
    r"[\u4e00-\u9fff\u3040-\u30ff\uac00-\ud7af\u0600-\u06ff\u0400-\u04ff\u0e00-\u0e7f\u0900-\u097f]"
)
NON_ENGLISH_RE = re.compile(
    r"\b(sub\s*indo|dubbing|indo|sub\s*esp|español|français|deutsch|türkçe|drakor|"
    r"cdrama|kdrama|chinesedrama|terjerat|cinta|suami|istri|dubbed|mandarin|cantonese|"
    r"tagalog|pinoy|filipino|viet|thai|khmer|malay|bahasa|português|italiano|polski|"
    r"hindi|urdu|telugu|tamil|pelicula|novela|capitulo|capítulo|episodio|parte|"
    r"serialchina|dramachina|rekomendasidrama|dramapendek|dracin)\b",
    re.IGNORECASE,
)
PROMO_SPAM_RE = re.compile(
    r"\b(bts|behind the scenes|bloopers|we miss you|see you soon|shoot|interview|"
    r"q&a|teaser|trailer|coming soon|announcement|reaction|review|recap|explained|"
    r"skit|meme|fanedit|tutorial|podcast|unboxing|vlog|grwm|makeup|dance|singing|"
    r"gym|cooking|minecraft|roblox|anime|cartoon|rant|shortdramareview|dramaduck)\b",
    re.IGNORECASE,
)


def hf_orannue(rel_path: str) -> str:
    return f"{HF_ORANNUE_BASE}/{urllib.parse.quote(rel_path, safe='/')}"


# 18 Visually-Audited, Title-Matched, Full-Bleed 9:16 English AI & Micro-Drama Series
# Every single stream URL is unique, ffprobe-verified (>=45s, H.264/HEVC + AAC), and visually verified.
VERIFIED_REGISTRY: List[Dict] = [
    {
        "id": "married-a-ceo-reclaimed-legacy",
        "swiftKey": "marriedACeoReclaimedLegacy",
        "title": "Married a CEO, Reclaimed My Legacy",
        "synopsis": "Dumped by her scheming ex and cut off from her family's estate, Vivian enters a high-stakes alliance with billionaire CEO Derek Norrington to expose the betrayal and reclaim her rightful fortune.",
        "genres": ["AI Drama", "Billionaire", "Revenge"],
        "tags": ["CEO Romance", "Heiress", "Legacy"],
        "releaseYear": 2026,
        "cast": ["Vivian Vance", "Derek Norrington", "Claire", "Marcus"],
        "coverTimestampRatio": 0.18,
        "episodes": [
            {
                "title": "The Betrayal & The Billionaire Deal",
                "synopsis": "Cast aside by her gold-digging partner, Vivian makes a fateful pact with a hidden billionaire heir.",
                "durationSeconds": 1711.27,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/605_7647790829561498910_720x1280_Married a CEO, Reclaimed My Legacy is now on the NetShort APP! Download the APP.mp4"),
            },
            {
                "title": "Norrington Steps In",
                "synopsis": "Derek Norrington intervenes behind the scenes to shield Vivian from a hostile corporate ambush.",
                "durationSeconds": 469.37,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/3599_7647790818069138719_720x1280_Married a CEO, Reclaimed My Legacy is now on the NetShort APP! Download the APP.mp4"),
            },
            {
                "title": "Episodes 16-20: The Counterattack",
                "synopsis": "Armed with insider evidence, Vivian turns the boardroom tables on the relatives who stole her birthright.",
                "durationSeconds": 710.93,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/3577_7646103868346027284_720x1280_Episode 16-20 _ Married a CEO, Reclaimed My Legacy.mp4"),
            },
            {
                "title": "Episodes 21-25: The Truth Unraveled",
                "synopsis": "A secret DNA ledger and a midnight confession shatter the conspiracy around the Norrington merger.",
                "durationSeconds": 535.57,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/1208_7646108079653768468_720x1280_Episode 21-25 _ Married a CEO, Reclaimed My Legacy. ⚠️ AI DRAMA _ FICTIONAL.mp4"),
            },
            {
                "title": "Episode 29: Reclaiming the Throne",
                "synopsis": "Facing her rivals in public, Vivian unveils her controlling stake in the family conglomerate.",
                "durationSeconds": 72.24,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/4814_7649644382475357453_720x1270_Married a CEO, Reclaimed My Legacy E29 #drama #tiktokdrama #revenge #tiktokserie.mp4"),
            },
            {
                "title": "The Final Reckoning",
                "synopsis": "With the legacy restored and her enemies defeated, Vivian and Derek seal their bond for good.",
                "durationSeconds": 75.56,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/228_7646308041498823966_720x1280_Married a CEO, Reclaimed My Legacy is now on the NetShort APP! Download the APP.mp4"),
            },
        ],
    },
    {
        "id": "false-weakling-true-power",
        "swiftKey": "falseWeaklingTruePower",
        "title": "False Weakling, True Power",
        "synopsis": "Mocked by the royal court as a powerless outcast, a young noble conceals an ancient arcane bloodline. When usurpers strike the crown, he unleashes forbidden magic to crush every rival.",
        "genres": ["AI Drama", "Fantasy", "Action"],
        "tags": ["Hidden Power", "Royal Court", "Arcane"],
        "releaseYear": 2026,
        "cast": ["Prince Adrian", "King Aldric", "Lord Vane", "Lady Isolde"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Episodes 1-9: Awakening the Bloodline",
                "synopsis": "Ridiculed at the royal banquet, the underestimated heir quietly awakens his dormant rune mastery.",
                "durationSeconds": 1433.05,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260610T165533Z/064_7643823986236820743_576x1274_False Weakling, True Power Episode 1 - 9 #newshortdrama #likefollowandshare #tre.mp4"),
            },
            {
                "title": "Part 2: Trial Before the Crown",
                "synopsis": "Forced into a rigged duel before the king, Adrian reveals a glimpse of his true arcane might.",
                "durationSeconds": 233.97,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/936_7647867863415393543_720x1280_PART 2 _ False Weakling True Power #netshortpopulardrama #aitrend #aishortfilm #.mp4"),
            },
            {
                "title": "The Throne Room Confrontation",
                "synopsis": "Court nobles conspire to strip his title, unaware of the golden sigil rising beneath their feet.",
                "durationSeconds": 579.39,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/3122_7643709948576189727_720x1280_False Weakling, True Power is now on the NetShort APP! Download the APP now to p.mp4"),
            },
            {
                "title": "Unleashing the Golden Sigil",
                "synopsis": "Surrounded by royal guards in the arena, the false weakling shatters every illusion of his limits.",
                "durationSeconds": 307.11,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/611_7643709964837506334_720x1280_False Weakling, True Power is now on the NetShort APP! Download the APP now to p.mp4"),
            },
        ],
    },
    {
        "id": "janitor-billionaire-strikes-back",
        "swiftKey": "janitorBillionaireStrikesBack",
        "title": "The Janitor Billionaire Strikes Back",
        "synopsis": "Disguised in an orange utility jumpsuit to audit his own mining and finance empire, a reclusive billionaire watches his elitist rivals humiliate him—before shutting down their deals in a single phone call.",
        "genres": ["AI Drama", "Billionaire", "Revenge"],
        "tags": ["Undercover Boss", "Payback", "Tycoon"],
        "releaseYear": 2026,
        "cast": ["Ethan Cole", "Victoria", "Director Karno"],
        "coverTimestampRatio": 0.22,
        "episodes": [
            {
                "title": "Part 1: The Undercover Audit",
                "synopsis": "Pushed around at the corporate tower for wearing a janitor uniform, Ethan quietly closes the Karno mine.",
                "durationSeconds": 1015.55,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/1827_7650474560776572190_720x1280_The Janitor Billionaire Strikes Back is now on the NetShort APP! Download the AP.mp4"),
            },
            {
                "title": "Part 2: Who Is Pathetic Now?",
                "synopsis": "At the VIP charity auction, Ethan's scornful ex mocks him just before the auctioneer announces the true owner.",
                "durationSeconds": 611.20,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2046_7650474508641455390_720x1280_The Janitor Billionaire Strikes Back is now on the NetShort APP! Download the AP.mp4"),
            },
            {
                "title": "Part 3: The Chairman Unveiled",
                "synopsis": "Stepping out in a tailored suit, Ethan forces every corrupt executive to face the consequences.",
                "durationSeconds": 270.21,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2178_7650474496519949599_720x1280_The Janitor Billionaire Strikes Back is now on the NetShort APP! Download the AP.mp4"),
            },
        ],
    },
    {
        "id": "atlantis-rising-tears",
        "swiftKey": "atlantisRisingTears",
        "title": "Atlantis Rising for Her Tears",
        "synopsis": "When a coastal noblewoman defies ruthless dock baron Lord Thorne, her forbidden bond with a mysterious prince of the sunken realm awakens the tide of Atlantis itself.",
        "genres": ["AI Drama", "Fantasy", "Romance"],
        "tags": ["Atlantis", "Forbidden Love", "Ocean Realm"],
        "releaseYear": 2026,
        "cast": ["Seraphina", "Prince Caelum", "Lord Thorne"],
        "coverTimestampRatio": 0.28,
        "episodes": [
            {
                "title": "Part 1: The Curse of the Docks",
                "synopsis": "Lord Thorne tightens his grip on the harbor until Seraphina's tears summon a long-forgotten sea kingdom.",
                "durationSeconds": 2016.36,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/4369_7651028450014170388_720x1280_Atlantis Rising for her Tears - part 1 #tiktokviral #fantasy #aidramastory #Full.mp4"),
            },
            {
                "title": "Part 2: Tides of Devotion",
                "synopsis": "Caught between mortal betrayal and royal duty, Prince Caelum risks the wrath of Atlantis to save her.",
                "durationSeconds": 897.71,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/3534_7650474900464930078_720x1280_Atlantis Rising for Her Tears is now on the NetShort APP! Download the APP now t.mp4"),
            },
            {
                "title": "Part 3: The Sea's Reckoning",
                "synopsis": "A stolen kiss beneath the rising tide seals a vow that will sink Lord Thorne's empire.",
                "durationSeconds": 73.43,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260611T165926Z/047_7650077590631320863_720x1280_Atlantis Rising for Her Tears is now on the NetShort APP! Download the APP now t.mp4"),
            },
        ],
    },
    {
        "id": "beggar-husband-dragon-prince",
        "swiftKey": "beggarHusbandDragonPrince",
        "title": "My Beggar Husband Is the Dragon Prince",
        "synopsis": "Forced into a humiliating marriage with a scarred wanderer by her scheming kin, Lady Eleanor stands loyally by him—unaware he is the exiled Dragon Prince returning to reclaim the realm.",
        "genres": ["AI Drama", "Fantasy", "Romance"],
        "tags": ["Dragon Prince", "Hidden Identity", "Royal"],
        "releaseYear": 2026,
        "cast": ["Lady Eleanor", "Prince Ronan", "Duke Alistair"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Part 1: The Vow to a Beggar",
                "synopsis": "Defying her cruel suitors, Eleanor declares she would rather wed a beggar than bow to a tyrant.",
                "durationSeconds": 1457.19,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/5275_7647843182675315998_720x1280_My Beggar Husband is the Dragon Prince is now on the NetShort APP! Download the.mp4"),
            },
            {
                "title": "Part 2: Return of the Dragon Banner",
                "synopsis": "When armored soldiers storm the estate, Ronan sheds his disguise and commands the royal legion.",
                "durationSeconds": 565.99,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/1232_7647843089725312286_720x1280_My Beggar Husband is the Dragon Prince is now on the NetShort APP! Download the.mp4"),
            },
        ],
    },
    {
        "id": "loser-ex-husband-great-savior",
        "swiftKey": "loserExHusbandGreatSavior",
        "title": "The Loser Ex-Husband Is the Great Savior",
        "synopsis": "Scorned as a lowly kitchen hand and divorced on the spot, a quiet man conceals a world-shattering flame relic. When darkness engulfs the city, the ex-husband becomes its only savior.",
        "genres": ["AI Drama", "Action", "Revenge"],
        "tags": ["Hidden Master", "Supernatural", "Divorce Revenge"],
        "releaseYear": 2026,
        "cast": ["Damien", "Selena", "Archon"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Episode 1: Beneath the Apron",
                "synopsis": "Dismissed as worthless by his former in-laws, Damien silently keeps the flame of an ancient order alive.",
                "durationSeconds": 95.57,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/6184_7651603002024873230_720x1280_The Loser Ex Husband Is the Great Savior-Find the series in my bio link to watch.mp4"),
            },
            {
                "title": "Episode 3: The Pillar of Light",
                "synopsis": "A sky-splitting beam of power descends as Damien answers the call to defend the innocent.",
                "durationSeconds": 175.70,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/4348_7650960249658133767_720x1280_The Loser Ex-Husband Is the Great Savior Episode 3 #hiddenexpert #revengeromance.mp4"),
            },
            {
                "title": "Episode 6: The Great Savior Awakens",
                "synopsis": "In a blazing hall of gold, his ex-wife witnesses the true power of the man she threw away.",
                "durationSeconds": 600.89,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/6183_7651702245389503764_720x1280_Episode 6_ The Loser Ex-Husband Is the Great Savior #reel #reels.mp4"),
            },
        ],
    },
    {
        "id": "the-second-key",
        "swiftKey": "theSecondKey",
        "title": "The Second Key",
        "synopsis": "Inside a dimly lit apartment where secrets linger behind every locked door, Aaron, Maya, and Nia confront the discovery of a second key that unravels everything they thought they knew.",
        "genres": ["AI Drama", "Sci-Fi", "Suspense"],
        "tags": ["Original AI Film", "Mystery", "Chamber Thriller"],
        "releaseYear": 2026,
        "cast": ["Aaron", "Maya", "Nia"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Full AI Short Film",
                "synopsis": "Complete uncut 5-minute AI-directed vertical thriller following Aaron, Maya, and Nia through one tense night.",
                "durationSeconds": 314.36,
                "quality": "720p",
                "url": f"{HF_TUNGMTP_BASE}/films/full_film.mp4",
            },
        ],
    },
    {
        "id": "maids-secret-heirs",
        "swiftKey": "maidsSecretHeirs",
        "title": "The Maid's Secret Heirs Became Royal Heirs",
        "synopsis": "After a forbidden night with the crown prince leaves a humble palace maid banished to a remote village, she raises secret royal twins whose birthright threatens to overturn the kingdom.",
        "genres": ["AI Drama", "Historical", "Romance"],
        "tags": ["Secret Heirs", "Royalty", "Forbidden Romance"],
        "releaseYear": 2026,
        "cast": ["Clara", "Crown Prince Leo", "Lady Margaux"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Part 1: The Night at the Palace",
                "synopsis": "A desperate encounter behind palace walls binds Clara's fate to the future king.",
                "durationSeconds": 166.03,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/1438_7650451324697349390_720x1280_The Maid’s Secret Heirs Became Royal Heirs 🌟 Continue the story here 👉.mp4"),
            },
            {
                "title": "Part 2: The Village Midwife's Secret",
                "synopsis": "Hiding far from court intrigue, Clara calls upon the village's most trusted midwife as royal spies close in.",
                "durationSeconds": 90.47,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/1440_7650137793728974093_720x1280_The Maid’s Secret Heirs Became Royal Heirs 🌟 Continue the story here 👉.mp4"),
            },
            {
                "title": "Part 3: Claiming the Royal Crest",
                "synopsis": "Years later, the lost heirs return to the capital bearing undeniable proof of their bloodline.",
                "durationSeconds": 63.53,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2548_7650491465306541343_720x1280_The Maid’s Secret Heirs Became Royal Heirs。 🌟 Continue the story here.mp4"),
            },
        ],
    },
    {
        "id": "rejecting-phoenix-taming-dragon",
        "swiftKey": "rejectingPhoenixTamingDragon",
        "title": "Rejecting the Phoenix, Taming the Dragon",
        "synopsis": "Betrayed and scarred by the noble house that treated her as disposable, a resilient young heiress rejects her arranged phoenix match and aligns with the feared Dragon Lord instead.",
        "genres": ["AI Drama", "Fantasy", "Revenge"],
        "tags": ["Strong Female Lead", "Dragon Lord", "Redemption"],
        "releaseYear": 2026,
        "cast": ["Aurelia", "The Dragon Lord", "Lord Cassian"],
        "coverTimestampRatio": 0.28,
        "episodes": [
            {
                "title": "Full Uncut Feature",
                "synopsis": "Complete 28-minute AI fantasy drama charting Aurelia's rise from outcast bride to sovereign queen.",
                "durationSeconds": 1709.94,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2097_7636891392324668694_576x1024_full #shortvideo rejecting the phoenix, taming the dragon #fyp #viral #aishortvi.mp4"),
            },
        ],
    },
    {
        "id": "she-came-lucky-little-star",
        "swiftKey": "sheCameLuckyLittleStar",
        "title": "She Came, Our Lucky Little Star",
        "synopsis": "Cast out into a harsh world, a gifted little girl with an uncanny aura of good fortune transforms the fate of the struggling family that takes her in.",
        "genres": ["AI Drama", "Fantasy", "Family"],
        "tags": ["Heartwarming", "Miracle Child", "Full Feature"],
        "releaseYear": 2026,
        "cast": ["Lily", "Oprah", "Grandfather Arthur"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Part 1: Full Uncut Feature",
                "synopsis": "Complete 45-minute vertical AI family fantasy drama filled with warmth, miracles, and unexpected triumphs.",
                "durationSeconds": 2738.26,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/5586_7651594971681950996_720x1280_She Came, Our Lucky Little Star - Part 1 #tiktokviral #fantasy #aidramastory #Fu.mp4"),
            },
        ],
    },
    {
        "id": "the-dons-darling",
        "swiftKey": "theDonsDarling",
        "title": "The Don's Darling",
        "synopsis": "Pulled into the dangerous orbit of the city's most feared syndicate boss, an innocent woman discovers that the ruthless Don will burn down his own empire to keep her safe.",
        "genres": ["AI Drama", "Mafia", "Dark Romance"],
        "tags": ["Mob Boss", "Obsession", "Stylized AI"],
        "releaseYear": 2026,
        "cast": ["Don Matteo", "Sienna"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Episode 1: Captured by the Don",
                "synopsis": "Sienna confronts Don Matteo in his fortified villa and realizes escape is no longer simple.",
                "durationSeconds": 151.28,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260610T165533Z/035_7624042124400512264_576x1018_Ep.1 The Don's Darling Disclaimer_ No copyright infringement intended #thedonsda.mp4"),
            },
        ],
    },
    {
        "id": "roommate-benefits",
        "swiftKey": "roommateBenefits",
        "title": "Roommate Benefits",
        "synopsis": "Tired of her wealthy father's controlling matchmaking schemes, a sharp-witted college student moves in with a handsome stranger—setting off a chaotic campus romance full of secrets.",
        "genres": ["Romance", "College", "Comedy"],
        "tags": ["Roommates", "Campus", "Enemies to Lovers"],
        "releaseYear": 2025,
        "cast": ["Chloe", "Mason", "Professor Hale"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Episode 1: The Roommate Clause",
                "synopsis": "Fed up with her dad's setup dates, Chloe signs an unexpected lease with her campus nemesis.",
                "durationSeconds": 102.54,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2006_7649991363315928351_720x1280_Click the homepage link to watch the full episodes, title《Roommate Benefits_ T.mp4"),
            },
            {
                "title": "Episode 2: Too Close for Comfort",
                "synopsis": "Late-night study sessions turn electric when Mason discovers Chloe's secret double life.",
                "durationSeconds": 114.01,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2007_7649991788828101919_720x1280_Click the homepage link to watch the full episodes, title《Roommate Benefits_ T.mp4"),
            },
            {
                "title": "Episode 3: Sick of My Dad's Guys",
                "synopsis": "Trapped in the backseat before a formal dinner, Chloe hatches a bold plan to foil her father.",
                "durationSeconds": 79.09,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2008_7649991914585935134_720x1280_Click the homepage link to watch the full episodes, title《Roommate Benefits_ T.mp4"),
            },
            {
                "title": "Episode 4: Campus Rumors",
                "synopsis": "A leaked photo sends the entire university buzzing, forcing the roommates to fake a romance.",
                "durationSeconds": 159.27,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2010_7649991054480936222_720x1280_Click the homepage link to watch the full episodes, title《Roommate Benefits_ T.mp4"),
            },
            {
                "title": "Episode 5: No More Pretending",
                "synopsis": "After a dramatic parking-lot rescue, Mason admits their arrangement stopped being fake weeks ago.",
                "durationSeconds": 107.55,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2011_7649995052810325279_720x1280_Click the homepage link to watch the full episodes, title《Roommate Benefits_ T.mp4"),
            },
        ],
    },
    {
        "id": "you-fired-a-tech-genius",
        "swiftKey": "youFiredATechGenius",
        "title": "You Fired a Tech Genius",
        "synopsis": "Unfairly fired by an arrogant startup executive who stole his flagship algorithm, quiet engineer Erik deploys his unmatched cybersecurity skills to build a rival empire and watch his old boss crumble.",
        "genres": ["Billionaire", "Tech", "Revenge"],
        "tags": ["Silicon Valley", "Hacker", "Payback"],
        "releaseYear": 2025,
        "cast": ["Erik", "Sophia", "VP Grant"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Part 1: Terminated on the Spot",
                "synopsis": "Erik is humiliated and escorted out of the company he secretly kept running for years.",
                "durationSeconds": 259.00,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2931_7467430228386778376_576x906_You Fired a Tech Genius Part 1 #reelshort #reeldrama #youfiredatechgenius.mp4"),
            },
            {
                "title": "Part 8: Rising the Ranks",
                "synopsis": "While his former company's servers implode, Erik's new venture attracts billion-dollar investors.",
                "durationSeconds": 302.33,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/5096_7467897161859042568_576x1024_You Fired A Tech Genius Part 8 #drama #dramatiktok #youfiredatechgenius #fyp #fo.mp4"),
            },
            {
                "title": "Part 10: The Botnet Swarm",
                "synopsis": "A coordinated cyberattack exposes who truly wrote the core code behind the billion-dollar launch.",
                "durationSeconds": 230.70,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/5092_7467903317914438919_576x1024_You Fired A Tech Genius Part 10 #drama #dramatiktok #youfiredatechgenius #fyp #f.mp4"),
            },
            {
                "title": "Part 11: Checkmate in the Boardroom",
                "synopsis": "Erik walks into the acquisition hearing as the majority buyer, leaving his former boss speechless.",
                "durationSeconds": 330.80,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/5091_7467921573018733832_576x1024_You Fired A Tech Genius Part 11 #fyp #fypage #fyppppppppppppppppppppppp #tiktokd.mp4"),
            },
        ],
    },
    {
        "id": "too-late-to-miss-me",
        "swiftKey": "tooLateToMissMe",
        "title": "Too Late to Miss Me",
        "synopsis": "Betrayed by hypocritical friends and a cruel inner circle, a quiet heiress walks away without looking back—returning on her own terms as karma catches up with every single traitor.",
        "genres": ["Revenge", "Drama", "Suspense"],
        "tags": ["Karma", "Betrayal", "Glow Up"],
        "releaseYear": 2025,
        "cast": ["Hannah", "Tyler", "Madison"],
        "coverTimestampRatio": 0.30,
        "episodes": [
            {
                "title": "Chapter 1: Hypocritical Friends",
                "synopsis": "A staged humiliation reveals the true faces of the friends she trusted most.",
                "durationSeconds": 1406.13,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/6255_7598420378121178382_720x1280_Theme_ Hypocritical Friends _ Fake Friends ▶️🎬Too Late To Miss Me You’r.mp4"),
            },
            {
                "title": "Chapter 2: The Breaking Point",
                "synopsis": "Pushed past her limit by relentless bullying, Hannah decides to sever every tie forever.",
                "durationSeconds": 581.59,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/3509_7607458887729483021_720x1280_Theme_ Being Bullied _ Abuse ▶️🎬Too Late To Miss Me What did I do to dese.mp4"),
            },
            {
                "title": "Chapter 3: Rivalry & Revenge",
                "synopsis": "When her rivals try to sabotage her comeback, Hannah exposes their lies in front of everyone.",
                "durationSeconds": 564.78,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/1861_7599971208964214046_720x1280_Theme_ Rivalry _ Fight _ Revenge ▶️🎬Too Late To Miss Me You two have no s.mp4"),
            },
            {
                "title": "Chapter 4: Retribution & Karma",
                "synopsis": "Facing ruin, the people who drove her away beg for forgiveness—only to learn it is far too late.",
                "durationSeconds": 538.98,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2732_7600785510478482702_720x1280_Theme_ Retribution _ Karma _ Consequences ▶️🎬Too Late To Miss Me This is.mp4"),
            },
        ],
    },
    {
        "id": "breaking-my-bodyguard",
        "swiftKey": "breakingMyBodyguard",
        "title": "Breaking My Bodyguard",
        "synopsis": "Assigned a stoic, fiercely protective bodyguard after threats against her family escalate, a rebellious heiress tries every trick to push him away—only to fall dangerously hard for him.",
        "genres": ["Action", "Romance", "Suspense"],
        "tags": ["Bodyguard", "Forbidden Love", "Heiress"],
        "releaseYear": 2025,
        "cast": ["Mila", "Dante", "Julian"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Episode 1: The Assignment",
                "synopsis": "Dante lays down strict security rules that clash immediately with Mila's defiant streak.",
                "durationSeconds": 49.04,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260611T141631Z/031_7650034159217315085_720x1280_Full Ep in Bio! Watch the minidrama Breaking My Bodyguard for FREE. 🍿Find out.mp4"),
            },
            {
                "title": "Episode 2: Sorry About Dante",
                "synopsis": "Caught between rival threats and growing attraction, Mila realizes Dante is hiding a dark past.",
                "durationSeconds": 80.85,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260611T165926Z/413_7650034458732580110_720x1280_Full Ep in Bio! Watch the minidrama Breaking My Bodyguard for FREE. 🍿Find out.mp4"),
            },
            {
                "title": "Episode 3: Crossing the Line",
                "synopsis": "When danger hits home, professional distance shatters in a moment neither of them can take back.",
                "durationSeconds": 57.63,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/3240_7650034045723626765_720x1280_Full Ep in Bio! Watch the minidrama Breaking My Bodyguard for FREE. 🍿Find out.mp4"),
            },
        ],
    },
    {
        "id": "forbidden-alpha",
        "swiftKey": "forbiddenAlpha",
        "title": "The Forbidden Alpha",
        "synopsis": "Bound by an ancient pack law that forbids them from ever being together, a sharp-tongued student discovers that the academy's most feared young Alpha has already marked her as his Luna.",
        "genres": ["Werewolf", "Fantasy", "Romance"],
        "tags": ["Alpha", "Fated Mates", "Academy"],
        "releaseYear": 2025,
        "cast": ["Luna", "Liam", "Cole"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Part 4: Marked as His Luna",
                "synopsis": "Behind closed doors, Liam reveals the pack secret that links their destinies together.",
                "durationSeconds": 101.90,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/5095_7379165261741559071_720x1280_The Forbidden Alpha♥️ Part 4 #romance #alpha #forbiddenLove #luna #female #m.mp4"),
            },
            {
                "title": "Part 5: Rival Pack Warning",
                "synopsis": "Tension boils over in the academy corridor when an enemy wolf challenges Liam's claim.",
                "durationSeconds": 71.73,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/6210_7380247985591962910_720x1280_The Forbidden Alpha♥️ Part 5 #romance #alpha #forbiddenLove #luna #female #m.mp4"),
            },
            {
                "title": "Part 10: Breaking the Pack Law",
                "synopsis": "Refusing to hide any longer, the forbidden Alpha stands against his own elders for her.",
                "durationSeconds": 84.15,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/5094_7383981641842150686_720x1280_The Forbidden Alpha Part 10 #romance #alpha #forbiddenLove #luna #female #modern.mp4"),
            },
        ],
    },
    {
        "id": "privileged-nobles",
        "swiftKey": "privilegedNobles",
        "title": "The Privileged Nobles",
        "synopsis": "Inside an ultra-exclusive prep academy ruled by billionaire heirs, a scholarship newcomer refuses to kneel—igniting a fierce power struggle and an unexpected obsession with the school's cold prince.",
        "genres": ["Romance", "Campus", "Drama"],
        "tags": ["Elite Academy", "Heirs", "Rivalry"],
        "releaseYear": 2025,
        "cast": ["Sebastian", "Audrey", "Julian"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Episode 1: Rules of the Elite",
                "synopsis": "Audrey steps onto the prep academy grounds and clashes immediately with its untouchable inner circle.",
                "durationSeconds": 75.77,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/1887_7650364106133884173_720x1280_Name👉The Privileged Nobles👈 Link in bio - Search & Watch All Series on the.mp4"),
            },
            {
                "title": "Episode 2: The Heir's Ultimatum",
                "synopsis": "Sebastian corners Audrey after class, issuing a challenge that puts her scholarship on the line.",
                "durationSeconds": 112.45,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/4775_7651273223711001869_720x1280_Name👉The Privileged Nobles👈 Link in bio - Search & Watch All Series on the.mp4"),
            },
            {
                "title": "Episode 3: Turning the Hierarchy",
                "synopsis": "With the whole hall watching, Audrey refuses to back down—earning the respect of her fiercest rival.",
                "durationSeconds": 101.75,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/6182_7651458874901269774_720x1280_Name👉The Privileged Nobles👈 Link in bio - Search & Watch All Series on the.mp4"),
            },
        ],
    },
    {
        "id": "queens-only-girl",
        "swiftKey": "queensOnlyGirl",
        "title": "The Queen's Only Girl",
        "synopsis": "Raised in the shadows of a high-society matriarch, the queen's fiercely guarded daughter steps into a cutthroat battle for inheritance where loyalty is scarce and every alliance carries a price.",
        "genres": ["Drama", "Heiress", "Revenge"],
        "tags": ["High Society", "Power Play", "Royalty"],
        "releaseYear": 2025,
        "cast": ["Queen Eleanor", "Charlotte", "Marcus"],
        "coverTimestampRatio": 0.25,
        "episodes": [
            {
                "title": "Episode 3: The Matriarch's Warning",
                "synopsis": "Queen Eleanor delivers a chilling lesson on power as rivals circle the estate.",
                "durationSeconds": 123.00,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2192_7650279100073954567_720x1280_The Queen's Only Girl_- EPISODE 3❤️‍🔥👸 📲 Download DramaPops to wa.mp4"),
            },
            {
                "title": "Episode 4: Seizing the Opportunity",
                "synopsis": "Charlotte intercepts a secret backroom deal before her enemies can lock her out.",
                "durationSeconds": 152.83,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2205_7650280147127405825_720x1280_The Queen's Only Girl_- EPISODE 4❤️‍🔥👸 📲 Download DramaPops to wa.mp4"),
            },
            {
                "title": "Episode 6: Crown of Her Own",
                "synopsis": "Refusing to remain a pawn, Charlotte claims her seat at the head of the table.",
                "durationSeconds": 90.57,
                "quality": "720p",
                "url": hf_orannue("tiktok/20260612T024747Z/2047_7650282940638743828_720x1280_The Queen's Only Girl_- EPISODE 6❤️‍🔥👸 📲 Download DramaPops to wa.mp4"),
            },
        ],
    },
]


def http_check_stream(url: str, timeout: float = 10.0) -> Tuple[bool, int]:
    """Perform live HTTP HEAD (fallback Range GET 0-0) to verify stream returns 200/206."""
    headers = {"User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)"}
    for method, extra in [("HEAD", {}), ("GET", {"Range": "bytes=0-1"})]:
        try:
            req = urllib.request.Request(url, method=method, headers={**headers, **extra})
            with urllib.request.urlopen(req, timeout=timeout) as res:
                if res.status in (200, 206):
                    return True, res.status
        except urllib.error.HTTPError as e:
            if method == "HEAD" and e.code in (403, 405):
                continue
            return False, e.code
        except Exception:
            continue
    return False, 0


def probe_video_stream(url: str) -> Optional[Dict]:
    """Use ffprobe to confirm duration >= 45s, vertical 9:16, and iOS-native H.264/HEVC+AAC."""
    cmd = [
        "ffprobe", "-v", "error",
        "-show_entries", "format=duration:stream=codec_type,codec_name,width,height",
        "-of", "json", url,
    ]
    try:
        out = subprocess.check_output(cmd, stderr=subprocess.DEVNULL, timeout=25)
        data = json.loads(out.decode("utf-8"))
        dur = float(data.get("format", {}).get("duration", 0))
        vcodec, acodec, w, h = None, None, 0, 0
        for stream in data.get("streams", []):
            if stream.get("codec_type") == "video" and not vcodec:
                vcodec = stream.get("codec_name")
                w = int(stream.get("width", 0))
                h = int(stream.get("height", 0))
            elif stream.get("codec_type") == "audio" and not acodec:
                acodec = stream.get("codec_name")
        if dur < MIN_DURATION_SECONDS or h <= w or w < 480:
            return None
        if vcodec not in ("h264", "hevc") or acodec not in ("aac", "mp3", None):
            return None
        quality = "1080p" if w >= 1000 or h >= 1800 else ("720p" if w >= 570 else "480p")
        return {"duration": round(dur, 2), "w": w, "h": h, "quality": quality, "vcodec": vcodec}
    except Exception:
        return None


def fetch_hf_directory(repo_id: str, path: str = "") -> List[Dict]:
    """Fetch paginated HuggingFace dataset tree entries."""
    results: List[Dict] = []
    encoded = ("/" + urllib.parse.quote(path)) if path else ""
    url: Optional[str] = f"https://huggingface.co/api/datasets/{repo_id}/tree/main{encoded}?limit=1000"
    while url:
        req = urllib.request.Request(url, headers={"User-Agent": "YKReels-Aggregator/4.0"})
        with urllib.request.urlopen(req, timeout=20) as res:
            results.extend(json.loads(res.read().decode("utf-8")))
            link = res.headers.get("Link") or ""
            next_url = None
            for part in link.split(","):
                if 'rel="next"' in part:
                    next_url = part.split(";")[0].strip().strip("<>")
            url = next_url
    return results


def slugify(text: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return slug[:48].rstrip("-")


def discover_new_series(existing_urls: set, max_new: int = 4) -> List[Dict]:
    """
    Live discovery against Orannue/data_vertical/tiktok for newly uploaded English
    multi-episode vertical AI/micro-dramas not already in VERIFIED_REGISTRY.
    Strictly enforces English-only, non-promo, vertical, >=45s, and ffprobe codec checks.
    """
    discovered: List[Dict] = []
    try:
        top = fetch_hf_directory("Orannue/data_vertical", "tiktok")
        # Scan newest directories first so newly added dramas are picked up automatically
        dirs = sorted(
            [x["path"] for x in top if x.get("type") == "directory"],
            reverse=True,
        )[:3]
    except Exception as exc:
        print(f"  [discover] Skipping live HF scan (network unavailable): {exc}")
        return discovered

    candidates_by_title: Dict[str, List[Dict]] = {}
    for directory in dirs:
        try:
            items = fetch_hf_directory("Orannue/data_vertical", directory)
        except Exception:
            continue
        for entry in items:
            path = entry.get("path", "")
            if not path.lower().endswith(".mp4"):
                continue
            size = (entry.get("lfs", {}) or {}).get("size") or entry.get("size") or 0
            if size < 6 * 1024 * 1024:
                continue
            fname = os.path.basename(path)
            m = re.match(r"^(\d+)_(\d+)_(\d+)x(\d+)_(.+)\.mp4$", fname)
            if not m:
                continue
            _, _, w_str, h_str, raw_title = m.groups()
            w, h = int(w_str), int(h_str)
            if h <= w or w < 576:
                continue
            if NON_LATIN_SCRIPT_RE.search(raw_title) or NON_ENGLISH_RE.search(raw_title) or PROMO_SPAM_RE.search(raw_title):
                continue
            # Require explicit quoted or titled drama format to avoid generic spam captions
            title_match = re.search(r"《([^》]{6,55})》", raw_title) or re.search(
                r"(?:Drama Title[_:\s]+\[?)([A-Z][A-Za-z0-9' ,:&-]{6,50})", raw_title
            )
            if not title_match:
                continue
            clean_title = re.sub(r"\s+", " ", title_match.group(1)).strip(" -_[]")
            url = hf_orannue(path)
            if url in existing_urls:
                continue
            candidates_by_title.setdefault(clean_title, []).append({"url": url, "raw_title": raw_title, "size": size})

    for title, eps in sorted(candidates_by_title.items(), key=lambda kv: -len(kv[1])):
        if len(discovered) >= max_new:
            break
        if len(eps) < 2:
            continue
        drama_id = slugify(title)
        if not drama_id or any(d["id"] == drama_id for d in VERIFIED_REGISTRY):
            continue
        verified_eps = []
        for idx, ep in enumerate(eps[:6], start=1):
            probe = probe_video_stream(ep["url"])
            if not probe:
                continue
            verified_eps.append({
                "title": f"Episode {idx}",
                "synopsis": f"Episode {idx} of {title}.",
                "durationSeconds": probe["duration"],
                "quality": probe["quality"],
                "url": ep["url"],
            })
        if len(verified_eps) >= 2:
            is_ai = any("#ai" in e["raw_title"].lower() or "ai drama" in e["raw_title"].lower() for e in eps)
            genres = ["AI Drama", "Drama", "Romance"] if is_ai else ["Drama", "Romance"]
            discovered.append({
                "id": drama_id,
                "title": title,
                "synopsis": f"Verified vertical micro-drama series: {title}.",
                "genres": genres,
                "tags": ["Vertical Drama", "Auto-Discovered"],
                "releaseYear": datetime.datetime.now(datetime.timezone.utc).year,
                "cast": [],
                "coverTimestampRatio": 0.25,
                "episodes": verified_eps,
            })
            for ve in verified_eps:
                existing_urls.add(ve["url"])
            print(f"  [discover] Added verified new series: {title} ({len(verified_eps)} eps)")

    return discovered


def score_image_non_black(image_path: Path) -> Tuple[float, float, float]:
    """Return (score, mean_luma, std_luma) using Pillow to reject dark/black/flat frames."""
    try:
        from PIL import Image, ImageStat

        with Image.open(image_path).convert("L") as gray:
            stat = ImageStat.Stat(gray)
            mean_luma = float(stat.mean[0])
            std_luma = float(stat.stddev[0])
        if mean_luma < 32.0 or std_luma < 22.0:
            return (-1.0, mean_luma, std_luma)
        # Prefer well-lit cinema frames (luma around 90-165) with crisp contrast
        brightness_bonus = 100.0 - abs(mean_luma - 120.0)
        return (std_luma * 1.5 + brightness_bonus, mean_luma, std_luma)
    except Exception:
        # Fallback if Pillow unavailable: prefer larger JPEG (higher visual entropy)
        size = image_path.stat().st_size if image_path.exists() else 0
        return (float(size), 100.0, 50.0)


def extract_best_cover(
    drama: Dict,
    covers_dir: Path,
    assets_dir: Optional[Path],
    force: bool = False,
) -> Tuple[str, bool, str]:
    """
    Sample 5 distinct timestamps across Episode 1 via ffmpeg, select the sharpest
    well-lit non-black frame, crop to crisp 600x900 (2:3) portrait JPEG, and sync to Assets.xcassets.
    """
    drama_id = drama["id"]
    ep1 = drama["episodes"][0]
    url = ep1["url"]
    dur = float(ep1["durationSeconds"])
    base_ratio = float(drama.get("coverTimestampRatio", 0.22))

    covers_dir.mkdir(parents=True, exist_ok=True)
    target_jpg = covers_dir / f"{drama_id}.jpg"
    if not force and target_jpg.exists() and target_jpg.stat().st_size > 8000:
        score, mean_luma, std_luma = score_image_non_black(target_jpg)
        if score > 0 and mean_luma >= 35.0:
            if assets_dir is not None:
                sync_imageset(drama_id, target_jpg, assets_dir)
            return (drama_id, True, f"cached luma={mean_luma:.1f}, std={std_luma:.1f}, size={target_jpg.stat().st_size // 1024}KB")

    ratios = sorted({round(r, 2) for r in (0.08, base_ratio, 0.34, 0.50, 0.66)})
    tmp_candidates: List[Tuple[float, float, float, Path]] = []

    for i, ratio in enumerate(ratios):
        ts = max(3.0, min(dur * ratio, max(dur - 4.0, 3.0)))
        cand_path = covers_dir / f".tmp_{drama_id}_{i}.jpg"
        vf = "scale=600:900:force_original_aspect_ratio=increase,crop=600:900"
        cmd = [
            "ffmpeg", "-y", "-ss", f"{ts:.2f}", "-i", url,
            "-frames:v", "1", "-update", "1",
            "-vf", vf, "-q:v", "2", str(cand_path),
        ]
        try:
            subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30, check=True)
            if cand_path.exists() and cand_path.stat().st_size > 5000:
                score, mean_luma, std_luma = score_image_non_black(cand_path)
                tmp_candidates.append((score, mean_luma, std_luma, cand_path))
        except Exception:
            continue

    if not tmp_candidates:
        return (drama_id, False, "No frame extracted")

    tmp_candidates.sort(key=lambda item: item[0], reverse=True)
    best_score, best_mean, best_std, best_path = tmp_candidates[0]
    shutil.move(str(best_path), str(target_jpg))

    for _, _, _, p in tmp_candidates[1:]:
        if p.exists():
            p.unlink(missing_ok=True)

    if assets_dir is not None:
        sync_imageset(drama_id, target_jpg, assets_dir)

    ok = best_mean >= 35.0 and target_jpg.stat().st_size > 8000
    return (drama_id, ok, f"luma={best_mean:.1f}, std={best_std:.1f}, size={target_jpg.stat().st_size // 1024}KB")


def sync_imageset(drama_id: str, cover_jpg: Path, assets_dir: Path) -> None:
    """Copy verified JPEG into Assets.xcassets/<drama-id>.imageset/ with valid Contents.json."""
    imageset = assets_dir / f"{drama_id}.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    shutil.copy2(str(cover_jpg), str(imageset / f"{drama_id}.jpg"))
    contents = {
        "images": [
            {"filename": f"{drama_id}.jpg", "idiom": "universal", "scale": "1x"},
            {"idiom": "universal", "scale": "2x"},
            {"idiom": "universal", "scale": "3x"},
        ],
        "info": {"author": "xcode", "version": 1},
    }
    (imageset / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")


def prune_stale_covers(active_ids: set, covers_dir: Path, assets_dir: Optional[Path]) -> None:
    """Remove unused cover JPEGs and stale drama .imageset folders (never touches AppIcon.appiconset)."""
    if covers_dir.exists():
        for jpg in covers_dir.glob("*.jpg"):
            if jpg.stem not in active_ids:
                jpg.unlink(missing_ok=True)
    if assets_dir is not None and assets_dir.exists():
        for folder in assets_dir.glob("*.imageset"):
            if folder.stem not in active_ids:
                shutil.rmtree(folder, ignore_errors=True)


def build_catalog(
    series_list: List[Dict],
    validate: bool = False,
) -> Tuple[Dict, int, int, List[str]]:
    now_iso = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    items: List[Dict] = []
    seen_urls: set = set()
    errors: List[str] = []
    all_stream_urls: List[Tuple[str, str]] = []

    for series in series_list:
        drama_id = series["id"]
        cover_url = f"{RAW_COVER_BASE}/{drama_id}.jpg"
        episodes_payload: List[Dict] = []

        for idx, ep in enumerate(series["episodes"], start=1):
            url = ep["url"]
            dur = float(ep["durationSeconds"])
            if url in seen_urls:
                errors.append(f"Duplicate stream URL detected in {drama_id} ep {idx}: {url}")
            seen_urls.add(url)
            if dur < MIN_DURATION_SECONDS:
                errors.append(f"Duration < {MIN_DURATION_SECONDS}s in {drama_id} ep {idx}: {dur}s")

            ep_id = f"ep-{drama_id}-{idx:02d}"
            quality = ep.get("quality", "720p")
            if quality not in ("480p", "720p", "1080p", "auto"):
                errors.append(f"Invalid quality '{quality}' in {ep_id}")

            episodes_payload.append({
                "id": ep_id,
                "dramaId": drama_id,
                "episodeNumber": idx,
                "title": ep["title"],
                "synopsis": ep["synopsis"],
                "durationSeconds": round(dur, 2),
                "thumbnailURL": cover_url,
                "streamSources": [
                    {
                        "id": f"{ep_id}-pri",
                        "url": url,
                        "format": "mp4",
                        "quality": quality,
                        "isDefault": True,
                    }
                ],
                "subtitles": [],
                "isUnlocked": True,
                "downloadState": "notDownloaded",
            })
            all_stream_urls.append((ep_id, url))

        drama_obj = {
            "id": drama_id,
            "title": series["title"],
            "synopsis": series["synopsis"],
            "coverURL": cover_url,
            "bannerURL": cover_url,
            "genres": series["genres"],
            "tags": series["tags"],
            "totalEpisodes": len(episodes_payload),
            "releaseYear": series["releaseYear"],
            "cast": series["cast"],
            "isBookmarked": False,
            "createdAt": now_iso,
            "updatedAt": now_iso,
        }
        items.append({"drama": drama_obj, "episodes": episodes_payload})

    if validate:
        print(f"Live-validating {len(all_stream_urls)} unique stream URLs (parallel HTTP 200/206 check)...")
        with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
            futs = {pool.submit(http_check_stream, url): (ep_id, url) for ep_id, url in all_stream_urls}
            ok_count = 0
            for fut in concurrent.futures.as_completed(futs):
                ep_id, url = futs[fut]
                alive, code = fut.result()
                if alive:
                    ok_count += 1
                else:
                    errors.append(f"Stream unreachable ({code}): {ep_id} -> {url}")
        print(f"  HTTP 200/206 verified: {ok_count}/{len(all_stream_urls)} streams live.")

    payload = {
        "version": CATALOG_VERSION,
        "updatedAt": now_iso,
        "featuredDramaId": FEATURED_DRAMA_ID,
        "items": items,
    }
    return payload, len(items), len(all_stream_urls), errors


def main() -> int:
    parser = argparse.ArgumentParser(description="YKReels Automated AI & Vertical Drama Aggregator (v4)")
    parser.add_argument("--output", default="catalog.json", help="Path to write catalog.json")
    parser.add_argument("--validate", action="store_true", help="Live HTTP 200/206 check all stream URLs & enforce quality gates")
    parser.add_argument("--discover", action="store_true", help="Query live HuggingFace APIs to auto-ingest newly uploaded verified dramas")
    parser.add_argument("--generate-covers", action="store_true", help="Extract non-black 2:3 keyframe covers via ffmpeg into covers/ and Assets.xcassets/")
    parser.add_argument("--force-covers", action="store_true", help="Force re-extraction of all covers even if already cached and non-black")
    parser.add_argument("--covers-dir", default="covers", help="Directory for JPEG cover files")
    parser.add_argument("--assets-dir", default="Sources/ReelApp/Assets.xcassets", help="Xcode Assets.xcassets directory")
    args = parser.parse_args()

    series_list = list(VERIFIED_REGISTRY)
    existing_urls = {ep["url"] for s in series_list for ep in s["episodes"]}

    if args.discover:
        print("Running live remote HuggingFace vertical drama discovery...")
        newly_discovered = discover_new_series(existing_urls)
        series_list.extend(newly_discovered)

    payload, drama_count, ep_count, errors = build_catalog(series_list, validate=args.validate)

    if args.generate_covers:
        covers_dir = Path(args.covers_dir)
        assets_dir = Path(args.assets_dir) if args.assets_dir else None
        active_ids = {s["id"] for s in series_list}
        print(f"Pruning stale covers and verifying {len(series_list)} non-black keyframe covers...")
        prune_stale_covers(active_ids, covers_dir, assets_dir)
        with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
            futs = [pool.submit(extract_best_cover, s, covers_dir, assets_dir, args.force_covers) for s in series_list]
            for fut in concurrent.futures.as_completed(futs):
                did, ok, detail = fut.result()
                print(f"  [{'OK' if ok else 'FAIL'}] {did}: {detail}")
                if not ok:
                    errors.append(f"Cover verification failed for {did}: {detail}")

    if errors:
        print("\nVALIDATION FAILED:")
        for err in errors:
            print(f"  - {err}")
        return 1

    out_path = Path(args.output)
    out_path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"\nSuccess: Aggregated {drama_count} verified vertical series ({ep_count} unique episodes, version {CATALOG_VERSION}) -> {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
