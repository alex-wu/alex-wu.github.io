---
title: "SentinelML: catching misinformation at the speed of social media"
description: "My data analytics dissertation: FastText vs DistilBERT for misinformation detection. FastText was 239× faster for 8 points less accuracy, so I designed a hybrid that uses both."
pubDatetime: 2026-12-06T10:00:00Z
featured: true
draft: false
tags:
  - projects
  - machine-learning
  - nlp
  - research
  - python
ogImage: ../../assets/images/posts/sentinel-ml/slide-project-aims.jpg
---

A lie can travel halfway around the world while the truth is still putting on its shoes. These days the lie also has a recommendation algorithm. SentinelML asks a practical question: **can a lightweight model detect misinformation well enough, and fast enough, to keep up?**

It was my dissertation for the Higher Diploma in Science in Data Analytics at Dublin Business School (2025, First Class Honours). I compared a fast, lightweight model (**FastText**) with a slower, more accurate transformer (**DistilBERT**), then designed a system that gets the benefits of both.

> [!NOTE] At a glance
>
> - **Read the report:** [alex-wu.github.io/sentinel-ml](https://alex-wu.github.io/sentinel-ml/) (web) · [PDF](https://alex-wu.github.io/sentinel-ml/report/SentinelML-report.pdf)
> - **Presentation:** [slide by slide](https://alex-wu.github.io/sentinel-ml/presentation/) · [PDF](https://alex-wu.github.io/sentinel-ml/presentation/SentinelML-presentation.pdf)
> - **Source code:** [github.com/alex-wu/sentinel-ml](https://github.com/alex-wu/sentinel-ml) (code MIT, report CC BY 4.0)
> - **Headline:** FastText trains **47× faster** and classifies **239× faster**, for about **8 points** less accuracy
> - **Stack:** Python, FastText, Hugging Face Transformers (DistilBERT, MarianMT), PyTorch, Jupyter, Quarto

![SentinelML project aims: efficiently (fast training on low resources), scalably (fast inference and throughput at scale), accurately (about 75% accuracy at the lowest price of compute)](../../assets/images/posts/sentinel-ml/slide-project-aims.jpg)
_The three project aims, from the dissertation presentation._

## Why I built it

2024 was called "the year of democracy": about 1.5 billion ballots were cast in 73 elections. It was also a bumper year for misinformation.

The usual answer in machine learning is "use the biggest, most accurate model". But scale changes the problem. Roughly **500 million posts** go up on X every day, about **5,800 per second**. A model that is brilliant but takes 30 milliseconds per post needs serious GPU hardware to keep up, and that is a bill most fact-checkers, newsrooms and small platforms can't pay.

![Slide: why efficient, why not the most accurate? About 500 million posts per day on X, roughly 5,800 per second](../../assets/images/posts/sentinel-ml/slide-why-efficient.jpg)

So the research question was deliberately practical:

> **Do FastText's speed advantages justify its accuracy trade-off against a realistic transformer alternative?**

## What I did

In plain terms:

1. **Gathered the data.** I combined [FEVER](https://fever.ai/dataset/fever.html), a large fact-verification dataset, with [COVID-19 fake-news](https://huggingface.co/datasets/nanyy1025/covid_fake_news) statements.
2. **Fixed the imbalance.** False claims were only about 28% of the data, and a model trained on lopsided data learns to say "probably true" and call it a day.
3. **Trained two models** on exactly the same data: FastText, which is small and fast, and DistilBERT, which is a compact transformer and still much heavier.
4. **Measured more than accuracy.** I recorded training time, speed per prediction and memory use, because in production those decide what you can afford to run.
5. **Designed an architecture** that uses each model where it is strongest.

## Under the hood

### Making more lies, responsibly

To balance the classes without copying the same false claims, I generated **paraphrases** of them in two ways:

- **Back-translation:** translate English to German and back with MarianMT. "I'll give it some thought" comes back as "I will think about it": same meaning, new wording.
- **Masked-word replacement:** hide words and let BERT suggest plausible substitutes.

The model sees more variety, not just more copies.

![Data strategy slide: oversampling with back-translation from English to German and back to English, producing paraphrased variations of minority-class examples](../../assets/images/posts/sentinel-ml/slide-data-strategy.jpg)

### The contenders

- **FastText** (Facebook AI Research) with pretrained `wiki-news-300d-1M` word vectors. It is shallow, fast and happy on a CPU.
- **DistilBERT-base-uncased**, a distilled BERT that keeps about 97% of BERT's language understanding at 60% of the size. It is the "realistic" transformer: the one a small team could actually deploy.

> [!INFO]- Why only one epoch for DistilBERT?
> On purpose. I trained DistilBERT for a single epoch on an NVIDIA GTX 1060 to reflect the hardware a small organisation might actually have. That one epoch still took almost 4 hours. More epochs on bigger GPUs would likely widen the accuracy gap, which the report discusses. That's the point, though: the question was what's realistic, not what's possible with unlimited compute.

## Results

| Metric                     |     FastText | DistilBERT |  Difference |
| :------------------------- | -----------: | ---------: | ----------: |
| Accuracy (%)               |        74.36 |  **82.63** |   +8.27 pts |
| Precision (%)              |        74.31 |  **85.41** |  +11.10 pts |
| Recall (%)                 |        73.39 |  **78.13** |   +4.74 pts |
| F1 score (%)               |        73.84 |  **81.61** |   +7.77 pts |
| Training time              | **5.05 min** |     3.94 h |  47× faster |
| Inference time (ms/sample) |    **0.127** |      30.31 | 239× faster |
| Peak memory (MB)           |      **438** |        812 |    46% less |

_Best value in bold. Misinformation is the positive class. FastText was timed on a CPU and DistilBERT on a GPU, which flatters DistilBERT._

**DistilBERT wins on accuracy.** It is about 8 points better and noticeably more precise, so it raises fewer false alarms.

**FastText wins on everything that costs money.** It trains in 5 minutes instead of 4 hours, predicts in about a tenth of a millisecond, and uses roughly half the memory, all on an ordinary CPU. At 5,800 posts per second, that is the difference between one modest server and a GPU cluster.

> [!SUCCESS] The takeaway
> You don't have to choose. Use the cheap model for the easy cases and the expensive one for the hard ones.

## The hybrid architecture

That takeaway became the design proposed in the dissertation:

1. **FastText screens everything.** Every post is classified in well under a millisecond, with a confidence score.
2. **A confidence check routes the result.** Confident predictions are accepted straight away, and most traffic ends there.
3. **Uncertain cases escalate to DistilBERT,** which reads the text in context and handles sarcasm, nuance and tricky phrasing better.
4. **If something is flagged as misinformation,** the system returns neutral, reliable sources rather than just a red label.

![Hybrid architecture sequence diagram: text is preprocessed and classified by FastText; a confidence evaluator accepts confident results and escalates low-confidence cases to a BERT classifier; neutral sources are retrieved for flagged misinformation](../../assets/images/posts/sentinel-ml/hybrid-architecture.svg)

The report also proposes a **real-time learning loop**: low-confidence cases are collected, labelled by people, and fed back into periodic retraining. Misinformation keeps changing, so the model has to keep learning too.

## What I learned

- **"Best model" depends on the constraint.** Accuracy is one column in a table, and cost, latency and maintainability are the others. In production the other columns often decide.
- **The data work is the real work.** Choosing datasets, cleaning text and handling imbalance took more effort than training the models.
- **Honest framing matters.** A single epoch, a consumer GPU, timing on different hardware: I state every caveat up front, because a result only means something if you know its limits.

## For clients: what this shows I can do

If you're deciding whether you need the flashy AI model or the cheap fast one, this project is that analysis done properly:

- **Model selection on real business constraints:** cost, speed and accuracy together.
- **Benchmarking that holds up:** same data, same test set, every caveat stated.
- **Architecture that combines tools** instead of betting everything on one.
- **Clear communication** of technical trade-offs to non-technical decision makers.

## Read it, run it

- 📄 **Read the full report:** [alex-wu.github.io/sentinel-ml/report](https://alex-wu.github.io/sentinel-ml/report/) ([PDF](https://alex-wu.github.io/sentinel-ml/report/SentinelML-report.pdf))
- 🎞️ **Browse the presentation:** [alex-wu.github.io/sentinel-ml/presentation](https://alex-wu.github.io/sentinel-ml/presentation/)
- 📓 **Read the notebooks with saved outputs:** [proof-of-concept notebooks](https://alex-wu.github.io/sentinel-ml/appendices/01-preprocessing.html)
- 💻 **Get the source code:** [github.com/alex-wu/sentinel-ml](https://github.com/alex-wu/sentinel-ml)

![The SentinelML report website home page, with project summary, headline results and links to the report, presentation and notebooks](../../assets/images/posts/sentinel-ml/report-site.jpg)

Want to reproduce it? The repository has three notebooks that download the public datasets and train both models from scratch. Bring a GPU and a cup of tea for the back-translation step.
