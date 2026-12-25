# 反对知识圈地：我们为什么采用 MITNC-1.1

> ResetSophia 立场声明 · 2026-12-25  
> 适用于本组织维护的 Kairos 与 Philotes_MacOS 原创内容

## 我们看到了什么

2026 年 12 月 18 日，Anthropic 发布公告 [Expanding our safeguards on AI research](https://www.anthropic.com/news/expanding-safeguards-ai-research)。公告说，从下一代 Opus 模型开始，Anthropic 将阻止 Claude 协助用户研究：

- 大语言模型预训练数据；
- 分词器；
- 模型架构；
- 优化器；
- 缩放规律。

公告还表示，Anthropic 已调整公开模型的训练方式，以减慢模型继续提升大模型研发能力的速度；被策略拦截的请求会回退到较早的 Claude 模型。

Anthropic 把理由表述为 AI 安全、国家安全和防止模型加速自身改进。我们尊重对极端能力风险采取审慎措施的必要性，也承认安全与滥用防护是真实问题。但这次公告触及了一个更根本的问题：**谁有权获得知识，谁又有权决定别人能研究什么？**

## 我们反对的是一种不对称权力结构

在由 Dario Amodei 领导的 Anthropic 身上，我们看到的不是单纯的技术安全边界，而是一种令人警惕的知识圈地势能：

1. 前沿模型实验室从公开代码、论文、书籍、论坛和无数开源作者的劳动中受益；
2. 当这些公开知识转化成模型能力后，公众却被告知：同一类知识太危险，不能用来做研究；
3. 外部研究者被策略分类器、能力上限和旧模型回退限制，内部或受信任团队仍可使用不受同等限制的能力。

这不是反对一切安全限制。我们反对的是**拿走后限制返还、用公共知识建立私人能力壁垒**的不对称方向。

当规则一边要求公众接受“为了安全必须少研究”，另一边又让少数公司、受信任伙伴或特权机构继续掌握更强能力时，安全就可能从公共保护变成竞争护城河。长期下去，受损的不只是某个竞争者，而是开放科学的共同基础：

- 公共知识被少数实验室吸收，却不再以可用的能力返回公共；
- 独立研究者越来越难验证、复现或挑战前沿系统；
- 开源作者发现，自己的成果能成为模型公司的训练资料，却不能成为自己继续研究的工具；
- 知识逐渐依赖少数机构的许可、价格、身份和圈子。

我们把这称为 **知识圈地（Knowledge Capture）**。它不一定需要公开宣称垄断；只要能力、研究入口和规则制定权持续向少数机构集中，结果就是垄断性的。

## 为什么选择 MITNC-1.1

为了对这种不对称明确表态，ResetSophia 在 Kairos 和 Philotes_MacOS 采用 **MIT + No Capture License 1.1（MITNC-1.1）**。官方文本与背景见 [the-shop/mitnc](https://github.com/the-shop/mitnc)。

MITNC-1.1 不是禁止所有人使用我们的作品，也不是在代码里点名封杀每一个与 Anthropic 有关的人。它给绝大多数个人、研究者和企业保留类似 MIT 的广泛权利；只有当机构实际符合以下行为时，许可才停止：

- 用公开的第三方作品训练、后训练或委托开发通用 AI，同时限制公众从事合法科研、软件、防御性安全或 AI/ML 研究，却让内部或特权模型不受同等限制；
- 把前沿通用能力主要提供给邀请制、任意审查制、政府挑选或排他伙伴，而不给公众以公开、非歧视、实际可获得的条件使用实质同等的能力。

我们支持这种“按行为判断，而不是按身份羞辱”的结构，因为它同时提供了边界和退出机制：

- 对一般 AI 使用、普通商业应用、学术研究和开源协作保持开放；
- 对狭窄且真实的违法、恶意网络攻击、生物滥用等防护留出安全港；
- 如果相关机构停止触发行为并持续公开可验证 30 天，权利可以恢复；
- 不是永久仇恨名单，也不是针对某个人的攻击；
- 仍保留对公共文本和数据的挖掘权利保留条款，防止它们被单方面用于建立封闭壁垒。

在 Anthropic 当前的公开政策与 Claude 对公开模型的限制方式之下，我们认为其实质上符合“不对称研究限制”的问题域，因此选择用许可证表明：**公共知识不是免费燃料，开放社会也不应接受少数实验室单方面决定知识如何被使用。**

## 我们不是反对安全，而是反对把安全变成圈地工具

我们不主张鲁莽发布危险能力，也不鼓励骚扰、人身攻击或对任何企业员工的歧视。真正的安全措施应当是透明的、可审查的、尽量狭窄的，并同样约束制定规则的人。

我们反对的是双重标准：

- 如果某种前沿研究真的危险，它不应只对公众危险、对内部不危险；
- 如果公众不能研究，公众就应当能看见是谁、依据什么、持续多久作出限制；
- 公共知识滋养出的能力，不应只因为资本、身份或合作名单而成为少数人的财产；
- 安全讨论不能被用来掩盖商业优势的固化。

我们尊重 Anthropic 以及所有致力于负责任 AI 的研究者。我们反对的是制度形态：**从开放知识中获益，却以不对称方式限制开放知识继续生长。**

## 我们加入这个行列

我们加入 MITNC 行列，希望表达一个简单立场：

> 可以让作品被广泛使用、修改、分发和商业化；但不应允许少数机构一边吸收公共知识，一边垄断由公共知识长出的能力与未来。

从本声明发布起，Kairos 与 Philotes_MacOS 中由 ResetSophia 拥有版权的原创内容均按 MITNC-1.1 提供。第三方依赖、上游代码和各自声明的内容仍保留原许可证。该许可证是源代码可得的自定义许可，不是 OSI 认证的开源许可证；本文是项目立场与背景说明，不构成法律意见。

我们希望更多重视开放知识、研究自由和公平竞争的项目一起讨论、改进并采取行动。

---

## English summary

ResetSophia adopts the **MIT + No Capture License 1.1 (MITNC-1.1)** for original works in Kairos and Philotes_MacOS.

On December 18, 2026, Anthropic announced that its next Opus model would block research on pretraining data, tokenizers, architectures, optimizers, and scaling, while internal models remain unrestricted. That policy follows a broader pattern: closed AI labs benefit from publicly created knowledge, then restrict the public's access to the resulting capabilities.

We do not oppose proportionate safety measures. We oppose **asymmetric knowledge capture**: public knowledge becomes private capability, while independent researchers are capped, fall back to older models, or are excluded from frontier access.

MITNC-1.1 keeps broad rights for everyone who does not engage in Asymmetric Research Restriction or Asymmetric VIP Gating, includes narrow safety harbors, and restores rights after 30 days of publicly verifiable cure. It is a conduct-based source-available license, not an OSI open-source license.

Public knowledge should not be free fuel for closed power. We join the No Capture movement.
