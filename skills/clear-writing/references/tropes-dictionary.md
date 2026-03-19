# Tropes Dictionary

Full catalog of AI writing patterns to avoid. Each entry includes the pattern, bad examples, and a rewrite showing the fix.

Sources: [tropes.fyi](https://tropes.fyi/tropes-md), [Wikipedia: Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing)

---

## 1. Vocabulary

### Banned Words and Phrases

These words are statistically overrepresented in AI output. Replace with plain, specific alternatives or delete.

| Banned | Use instead |
|---|---|
| delve (into) | look at, examine, explore |
| tapestry | (delete - almost never needed) |
| landscape | field, area, market, (or be specific) |
| leverage (verb) | use |
| robust | strong, reliable, thorough |
| streamline | simplify, speed up |
| harness | use, apply |
| utilize | use |
| foster | support, encourage, build |
| pivotal | important, key |
| crucial | important |
| underscore | show, reveal, highlight (or delete the sentence) |
| showcase | show, display |
| encompass | include, cover |
| facilitate | help, enable, let |
| bolster | support, strengthen |
| spearhead | lead, start |
| paradigm | model, approach |
| synergy | (delete) |
| ecosystem | system, market, community |
| framework | system, structure, approach |
| arguably | (delete - either argue the point or don't) |
| remarkably | (delete) |
| fundamentally | (delete or say what changed) |
| certainly | (delete) |
| nestled | located, in |
| vibrant | (be specific about what makes it lively) |
| breathtaking | (be specific about what impresses) |
| groundbreaking | new, first |
| renowned | well-known, famous |
| profound | deep, serious |
| intricate | complex, detailed |
| rich (figurative) | (be specific) |
| diverse array | range, variety |
| myriad | many |
| multifaceted | (be specific about which facets) |
| overarching | main, broad |
| nuanced | (be specific about which nuances) |
| embark | start, begin |
| navigate | handle, deal with, work through |

### Banned Phrases

| Phrase | Fix |
|---|---|
| serves as / stands as | is |
| is a testament to | shows, proves |
| plays a vital/significant/crucial role | matters because (specific reason) |
| rich cultural heritage | (name the specific cultural elements) |
| broader trends / broader implications | (name the specific trends) |
| enduring legacy / lasting legacy | (say what specifically lasted) |
| natural beauty | (describe what you see) |
| commitment to excellence | (delete or say what they actually do) |
| diverse array of | range of, several |
| at the end of the day | (delete) |
| it goes without saying | (then don't say it) |
| in today's world / in today's landscape | now, today |
| the fact of the matter is | (delete, just state the fact) |
| indelible mark | (say what the mark actually is) |
| setting the stage for | before, leading to |
| a dynamic hub | (say what happens there) |
| boasts a | has |

### Magic Adverbs

Delete these. They add nothing:

quietly, deeply, fundamentally, remarkably, arguably, certainly, incredibly, essentially, literally (figurative use), simply, merely, truly, utterly, profoundly, seamlessly, effortlessly

Bad: "The system quietly orchestrates workflows across teams."
Fix: "The system routes tasks to the right team."

---

## 2. Sentence Patterns

### Negative Parallelism

The single most identifiable AI writing pattern.

Bad: "It's not bold. It's backwards."
Bad: "Feeding isn't nutrition. It's dialysis."
Bad: "It's not just about the beat riding under the vocals; it's part of the aggression."
Bad: "not because X, but because Y"

Fix: State what the thing IS. Drop the theatrical contrast.

Before: "This isn't a tool. It's a platform."
After: "This is a platform for building image pipelines."

### Tricolon Abuse

Three-item lists used for rhetorical rhythm rather than information.

Bad: "identity, payments, compute, distribution"
Bad: "workflows, decisions, and interactions"
Bad: "Products impress people; platforms empower them."

Fix: If three items genuinely matter, list them. If they're padding, cut to the one that matters.

### "The X? A Y." (Rhetorical Question Reveal)

Bad: "The result? Devastating."
Bad: "The worst part? Nobody saw it coming."
Bad: "The scary part? This attack vector is perfect for developers."

Fix: Just say it. "The attack vector works perfectly against developers."

### Anaphora Abuse

Bad: "They could expose... They could offer... They could provide..."
Bad: "They assume that users will pay... They assume that developers will build..."

Fix: Combine into one sentence or vary the structure.

### False Range

Bad: "From innovation to implementation to cultural transformation."
Bad: "From the singularity of the Big Bang to the grand cosmic web."
Bad: "From problem-solving and tool-making to scientific discovery, artistic expression, and technological innovation."

Fix: Pick the specific thing relevant to your point. "The tool handles implementation" not "from ideation to implementation to iteration."

### Gerund Fragment Litany

Bad: "Fixing small bugs. Writing straightforward features. Implementing well-defined tickets."
Bad: "Shipping faster. Moving quicker. Delivering more."

Fix: Write a real sentence. "Engineers spend most of their time on small bugs and well-defined tickets."

### Short Punchy Fragment Abuse

Bad: "He published this. Openly. In a book. As a priest."
Bad: "These weren't just products. And the software side matched. Then it professionalised."
Bad: "Platforms do."

One-word sentences and two-word fragments used for dramatic effect. One per piece is fine. Five in a row is a pattern.

### "Serves As" Copula Avoidance

Bad: "The building serves as a reminder of the city's heritage."
Bad: "Gallery 825 serves as LAAA's exhibition space."
Bad: "The station marks a pivotal moment in the evolution of regional transit."

Fix: Use "is." "Gallery 825 is LAAA's exhibition space."

---

## 3. Tone Traps

### Throat-Clearing

Bad: "Here's the kicker."
Bad: "Here's the thing about AI adoption."
Bad: "Here's where it gets interesting."
Bad: "Let's break this down step by step."
Bad: "Let's unpack what this really means."
Bad: "Let's dive in."

Fix: Delete. Start with the actual point.

### Think-of-It-As Metaphors

Bad: "Think of it like a highway system for data."
Bad: "Think of it as a Swiss Army knife for your workflow."
Bad: "It's like asking someone to buy a car they're only allowed to sit in while parked."

Fix: Describe what it actually does. If a metaphor is truly needed, use one that's specific to the domain, not a generic comparison.

### Imagine-a-World Openers

Bad: "Imagine a world where every tool you use, your calendar, your inbox..."
Bad: "In that world, workflows stop being collections of manual steps..."

Fix: Describe the real product or real feature. "The calendar syncs with your inbox" beats "imagine a world."

### False Vulnerability

Bad: "And yes, I'm openly in love with the platform model"
Bad: "And yes, since we're being honest: I'm looking at you, OpenAI"
Bad: "This is not a rant; it's a diagnosis"

Fix: Drop the performance of honesty. Just say the thing.

### Grandiose Stakes Inflation

Bad: "This will fundamentally reshape how we think about everything."
Bad: "will define the next era of computing"
Bad: "something entirely new"

Fix: Name what changes and for whom. "Teams using this ship 40% faster" is a claim you can verify. "Reshape everything" is noise.

### Truth-is-Simple Claims

Bad: "The reality is simpler and less flattering"
Bad: "History is unambiguous on this point"
Bad: "History is clear, the metrics are clear, the examples are clear"

Fix: Present the evidence. Let the reader judge if it's clear.

### Vague Attributions

Bad: "Experts argue that this approach has significant drawbacks."
Bad: "Industry reports suggest that adoption is accelerating."
Bad: "Observers have cited the initiative as a turning point."

Fix: Name the expert. Cite the report. Link the source. If you can't, delete the claim.

### Invented Concept Labels

Bad: "the supervision paradox"
Bad: "the acceleration trap"
Bad: "workload creep"

Fix: If you coined a term, say so. If the term exists, cite it. Do not present invented labels as established concepts.

### Worth-Noting Hedges

Bad: "It's worth noting that this approach has limitations."
Bad: "Importantly, we must consider the broader implications."
Bad: "Interestingly, this pattern repeats across industries."

Fix: Delete the hedge. Say the thing directly. "This approach has limitations."

### Editorializing

Bad: "it's important to note / remember / consider"
Bad: "no discussion would be complete without"
Bad: "in this article, we will explore"

Fix: Delete. The reader will decide what's important.

---

## 4. Significance Inflation

The most Wikipedia-specific category, but it appears everywhere AI writes.

### The "-ing" Analysis

Attaching a present participle phrase to the end of a sentence to manufacture significance.

Bad: "The population stood at 56,998 inhabitants, creating a lively community within its borders."
Bad: "The civil rights movement emerged as a powerful continuation of this struggle, emphasizing the importance of solidarity."
Bad: "Road networks helped solidify its role as a regional hub, contributing to the socio-economic development of the region."
Bad: "Consumers benefit from using their preferred mobile wallet, improving convenience."

Fix: Delete the "-ing" phrase. If the analysis matters, give it its own sentence with evidence.

Before: "The station was built in 1923, marking a pivotal moment in regional transit."
After: "The station was built in 1923."

### Promotional Language

Writing that reads like a tourism brochure or press release.

Bad: "Nestled within the breathtaking region of Gonder, Alamata stands as a vibrant town with a rich cultural heritage."
Bad: "offering a fascinating glimpse into the diverse tapestry of Ethiopia"
Bad: "captivates both residents and visitors alike"
Bad: "boasts a stunning natural beauty"
Bad: "The mall maintains a strong digital presence, particularly on Instagram."

Fix: State facts. "Alamata is a town in the Gonder region, population 45,000, known for its Thursday grain market."

### Legacy and Heritage Claims

Bad: "This etymology highlights the enduring legacy of the community's resistance."
Bad: "contributing to the region's rich cultural heritage"
Bad: "reflects the influence of French rotary designs on German manufacturers"
Bad: "preserving this endemic species is vital not only for ecological diversity but also for sustaining the cultural traditions"

Fix: If there is a documented legacy, cite it with a source. If not, delete the claim.

### Role and Significance Assertions

Bad: "plays a vital role in the ecosystem"
Bad: "holds a pivotal place in the East Central Railway Zone"
Bad: "underscoring its role as a dynamic hub of activity and culture"
Bad: "a watershed moment" / "a key turning point"

Fix: Say what it does, not how important it is. "The station connects Darbhanga to Delhi, Patna, and Kolkata" beats "holds a pivotal place."

---

## 5. Paragraph and Composition Patterns

### Fractal Summaries

Restating every point at the start and end of each section.

Bad: "In this section, we'll explore... [3000 words later] ...as we've seen in this section."
Bad: "And so we return to where we began."

Fix: Start with the first point. End when you've made the last one.

### Signposted Conclusions

Bad: "In conclusion, the future of AI depends on..."
Bad: "To sum up, we've explored three key themes..."
Bad: "In summary, the evidence suggests..."

Fix: If the piece needs a conclusion, write a final thought that adds something. Do not restate the article.

### Listicle in a Trench Coat

Bad: "The first wall is the absence of a free API... The second wall is..."
Bad: "The second takeaway is that... The third takeaway is that..."

Numbered ideas disguised as flowing prose.

Fix: Either write an actual numbered list or weave the points into prose naturally.

### One-Point Dilution

The same point, restated eight ways across 4000 words. Each section rephrases the thesis with a different metaphor but adds nothing new.

Fix: Make the point, support it with evidence, move on. If you have only one point, the piece should be short.

### Dead Metaphor Repetition

Bad: "The ecosystem needs ecosystems to build ecosystem value."
Bad: Using "walls and doors" 30+ times in the same article.

Fix: Use a metaphor once. If you need it again, the metaphor wasn't carrying its weight.

### Historical Analogy Stacking

Bad: "Apple didn't build Uber. Facebook didn't build Spotify. Stripe didn't build Shopify."
Bad: "Every major technological shift, the web, mobile, social, cloud, followed the same pattern."

Fix: One analogy, well-chosen, is enough. A list of them reads like a Wikipedia timeline.

### Content Duplication

The same section appearing twice, or the same sentence reworded in a different paragraph.

Fix: Ctrl+F before publishing.

---

## 6. Formatting

### Em-Dash Addiction

Bad: "The problem, and this is the part nobody talks about, is systemic."
Bad: "The tinkerer spirit didn't die of natural causes, it was bought out."
Bad: "Not recklessly, not completely, but enough, enough to matter."

Fix: Use commas, parentheses, colons, or split into two sentences. Never use em-dashes.

### Bold-First Bullets

Bad:
- **Security**: Environment-based configuration with...
- **Performance**: Lazy loading of expensive resources...
- **Scalability**: Horizontal auto-scaling across...

This pattern is acceptable only in genuine definition lists or glossaries. In all other contexts, write normal bullets.

### Unicode Decoration

Bad: "Input -> Processing -> Output"
Bad: Curly quotes in code or technical writing
Bad: Decorative arrows, bullet characters, or special symbols in prose

Fix: Use plain text. ASCII is fine.

### Overuse of Conjunctive Phrases

Bad: "Moreover, this approach..." / "Furthermore, the team..." / "In addition, the system..."

These words are not banned, but using them as paragraph openers paragraph after paragraph is a tell. Vary sentence openings. Often the transition word can simply be deleted.

---

## 7. Communication Leakage

Patterns where AI-to-user communication leaks into the writing.

### Sycophantic Openers

Bad: "Great question!" / "That's an excellent point." / "I'd be happy to help with that."

These should never appear in published writing. They are chatbot responses, not prose.

### Fill-in-the-Blank Artifacts

Bad: "[Your Company Name] is committed to [value proposition]."
Bad: "Insert relevant statistic here."

Review all output for template placeholders before publishing.

### Meta-Commentary

Bad: "In this article, we will explore..."
Bad: "As mentioned earlier..."
Bad: "As discussed in the previous section..."

Fix: Delete. The reader knows what article they're reading.
