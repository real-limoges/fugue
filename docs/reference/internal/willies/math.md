# Regret at One-Armed Willie's

## Introduction

One-Armed Willie's is a Phoenix LiveView demonstration of the multi-armed bandit problem.
Five gamblers, each following a different policy, play the same row of slot machines for a night of 1,000 rounds.
None of them knows how often each machine pays; each must learn it by pulling.
The demonstration scores them by regret: the money a gambler leaves on the table by not always playing the best machine.

This paper states the model as built, defines regret, and gives each policy's rule.
It then reports simulated nights in three scenarios: a steady floor, a floor whose odds change halfway through, and a steady night ten times as long.
It closes with how each policy's one setting trades off between the two kinds of floor.
Code is cited by module and function, all under `lib/fugue/willies/`.

## The Model

### The Floor

The floor has $K$ slot machines, five by default.
Machine $i$ pays \$1 with probability $p_i$ and nothing otherwise, so each pull is a Bernoulli draw.
`Floor.new/2` sets the default rates in Table 1.
The gap $\Delta_i$ is how far each machine falls short of the best one; Section 3 defines it.
The gamblers never see these rates.
They only see what each pull pays.

A night lasts $T = 1000$ rounds.
In each round $t$, every gambler pulls exactly one machine; call gambler $g$'s choice $a_t$.
`Floor.step/1` plays one round and refuses to play past round $T$.

| Machine | Rate $p_i$ | Gap $\Delta_i$ |
|---|---|---|
| Lucky Sevens | 0.22 | 0.33 |
| Cherry Bomb | 0.38 | 0.17 |
| Golden Bell | 0.55 | 0 |
| Diamond Mine | 0.31 | 0.24 |
| Lemon Drop | 0.14 | 0.41 |

Table: The default floor.
The Golden Bell is the best machine; Cherry Bomb is the hardest to tell apart from it.

### Shared Luck

Each round draws one outcome per machine, $X_{i,t} \sim \text{Bernoulli}(p_i)$, before anyone pulls.
Every gambler who pulls machine $i$ in round $t$ receives the same $X_{i,t}$.
So if two gamblers both pull the Golden Bell in a round, they both win or both lose.

This is the method of common random numbers.
Two gamblers who make the same choices get the same results.
Any difference in their scores comes from their choices and not from their luck.

### Winnings

A gambler's winnings after round $t$ are the payouts it has collected:

$$
W_t = \sum_{s=1}^{t} X_{a_s, s}
$$

Winnings are a whole number of dollars and display as `$X`.

## Regret

Regret is the money a gambler leaves on the table: what it expected to lose by not always playing the best machine.

Let $p^* = \max_i p_i$ be the best rate on the floor.
Each round, a gambler's regret grows by the gap between the best rate and the rate of the machine it chose:

$$
R_T = \sum_{t=1}^{T} \left( p^* - p_{a_t} \right)
$$

`Seat.play/4` adds this gap every round.
Regret displays as dollars and cents, `$X.XX`.

Regret uses the true rates, not the payouts.
A gambler that plays the best machine and loses ten times in a row still has zero regret, because it chose correctly.
Regret therefore measures decisions with the luck taken out, and the scoreboard and the chart rank by it.
In the literature this quantity is called pseudo-regret.

### Gaps Times Pulls

Write $\Delta_i = p^* - p_i$ for machine $i$'s gap, and $N_i(T)$ for how often the gambler pulled it.
Summing the per-round gaps machine by machine gives the same total:

$$
R_T = \sum_{i=1}^{K} \Delta_i \, N_i(T)
$$

One pull of Lemon Drop costs \$0.41 of regret.
Pulling every machine once costs $\sum_i \Delta_i = \$1.15$.

Regret never decreases.
Its slope says how a gambler is doing: a flat line means it is on the best machine, and a steep one means it is not.

### Winnings and Regret Together

Over a night, a gambler expects to win $T p^*$ dollars minus its regret:

$$
\mathbb{E}[W_T] = T p^* - R_T
$$

On the default floor a perfect gambler expects \$550 over 1,000 rounds.

### How Low Regret Can Go

No policy that learns can keep its regret flat, because telling machines apart takes pulls of the worse ones.
Lai and Robbins (1985) showed how many.
For any policy that does reasonably well on every floor, as $T$ grows,

$$
\liminf_{T \to \infty} \frac{\mathbb{E}[R_T]}{\ln T} \ \ge\ c = \sum_{i : \Delta_i > 0} \frac{\Delta_i}{\mathrm{KL}(p_i, p^*)},
\qquad
\mathrm{KL}(p, q) = p \ln \frac{p}{q} + (1 - p) \ln \frac{1 - p}{1 - q}
$$

The KL divergence measures how easily one pull tells rate $p_i$ from rate $p^*$.
On the default floor $c \approx 7.54$.
So in the long run regret must grow by at least about \$17.37 each time the night gets ten times longer ($c \ln 10$).
The bound speaks only about that growth rate; at any finite $T$ a policy's regret can sit below $c \ln T$.

### When the House Changes the Odds

`Floor.change_odds/1` rotates the list of rates by a random offset from 1 to $K - 1$.
Every machine takes another machine's rate, so the best machine always moves.
The set of rates is unchanged, so $p^*$ keeps its value.

Regret from then on is measured against the new rates.
A gambler still playing the old best machine now pays that machine's new gap every round.

## The Policies

The first four gamblers keep the same counts.
Before round $t$, $N_i$ is how often a gambler has pulled machine $i$, $S_i$ how often it paid, and $F_i = N_i - S_i$ how often it did not.
Its observed rate is

$$
\hat{p}_i = \frac{S_i}{N_i}
$$

`Tally` keeps these counts.
The Goldfish keeps faded versions of $S_i$ and $F_i$ instead (Section 4.5).
Where a rule picks the highest score and several machines tie, every gambler picks among them at random.
`Draw.best/2` does this for four of them; Section 4.4 covers the A/B tester's.

### The Greedy One: Epsilon-Greedy

The Greedy One pulls each machine once.
After that, each round it flips a weighted coin:

$$
a_t =
\begin{cases}
\text{a machine chosen uniformly at random} & \text{with probability } \varepsilon \\
\arg\max_i \hat{p}_i & \text{otherwise}
\end{cases}
$$

with $\varepsilon = 0.1$, set in `Floor.new/2` and applied in `Policy.EpsilonGreedy`.

The random rounds continue all night.
A random pull costs the average gap, $\frac{1}{K} \sum_i \Delta_i = 0.23$ on the default floor.
So the Greedy One's regret grows by at least $\varepsilon \times 0.23 = 0.023$ per round, even once it has found the best machine.
That floor comes to about \$23 over 1,000 rounds.
Its regret grows linearly with $T$.

### The Optimist: UCB1

The Optimist pulls each machine once.
After that, it scores each machine by its observed rate plus a bonus for uncertainty, and plays the highest score:

$$
U_i = \hat{p}_i + \sqrt{\frac{2 \ln n}{N_i}}
\qquad
a_t = \arg\max_i U_i
$$

where $n = \sum_i N_i$ is the number of pulls so far.
`Policy.UCB1.bounds/1` computes $U_i$.

The bonus shrinks as a machine is pulled more, because $N_i$ grows (Figure 1).
It grows slowly for a machine left alone, because $\ln n$ keeps rising.
So a neglected machine eventually gets another look, and a machine that keeps disappointing gets fewer.
This is "optimism in the face of uncertainty": every machine is assumed as good as it could plausibly be.

![The Optimist's exploration bonus against how often a machine has been pulled, at two points in a night.
The bonus shrinks with pulls and grows slowly with the night's total.](figures/bonus.pdf){width=78%}

Auer, Cesa-Bianchi and Fischer (2002) bound UCB1's expected regret by

$$
\mathbb{E}[R_T] \le \sum_{i : \Delta_i > 0} \frac{8 \ln T}{\Delta_i} + \left( 1 + \frac{\pi^2}{3} \right) \sum_i \Delta_i
$$

The bound grows with $\ln T$, so regret grows logarithmically, much slower than the Greedy One's straight line.
The bound is loose at this scale: on the default floor it allows about \$863 over 1,000 rounds.
It describes the growth rate and says little about the regret at any one horizon.

### The Bayesian: Thompson Sampling

The Bayesian keeps a belief about each machine's rate as a Beta distribution.
It starts from $\text{Beta}(1, 1)$, which is uniform: every rate from 0 to 1 is equally plausible.
Each win adds one to the first parameter and each loss adds one to the second.
So after $S_i$ wins and $F_i$ losses its belief is

$$
p_i \sim \text{Beta}(1 + S_i,\; 1 + F_i)
$$

`Policy.Thompson.posterior/2` returns these two parameters.
The belief narrows around the true rate as pulls accumulate (Figure 2).

![The Bayesian's belief about the Golden Bell after 0, 5, 20 and 100 pulls of one simulated sequence.
Each curve extends the pulls of the one before it.](figures/posterior.pdf){width=100%}

Each round, the Bayesian draws one guess from each machine's belief and plays the machine with the highest guess:

$$
\theta_i \sim \text{Beta}(1 + S_i,\; 1 + F_i)
\qquad
a_t = \arg\max_i \theta_i
$$

A machine the Bayesian is unsure about has a wide belief, so its guesses vary and it sometimes wins the draw.
A machine it is sure is bad has a narrow belief near a low rate, so it almost never wins.
Exploration fades by itself as the beliefs narrow; there is no $\varepsilon$ to tune.

The belief's mean is $\frac{1 + S_i}{2 + N_i}$, close to $\hat{p}_i$ once a machine has been pulled a few times.

Thompson (1933) proposed the rule.
Agrawal and Goyal (2012) proved its regret grows logarithmically, like UCB1's.
Later work showed it meets the Lai–Robbins rate of Section 3.3.

The Bayesian's page draws each belief's density.
`Posterior.density/3` evaluates it at 160 evenly spaced rates and scales it to unit area.
It works in log space so very narrow beliefs do not underflow.

#### Drawing from a Beta

A Beta draw is built from two Gamma draws.
If $X \sim \text{Gamma}(\alpha)$ and $Y \sim \text{Gamma}(\beta)$ are independent, then

$$
\frac{X}{X + Y} \sim \text{Beta}(\alpha, \beta)
$$

`Draw.gamma/2` draws $\text{Gamma}(\alpha)$ for $\alpha \ge 1$ by Marsaglia and Tsang's method (2000).
Set $d = \alpha - \tfrac{1}{3}$ and $c = 1 / \sqrt{9d}$.
Draw $x \sim \text{Normal}(0, 1)$ and $u \sim \text{Uniform}(0, 1)$, and let $v = (1 + c x)^3$.
Accept $d v$ when

$$
v > 0 \quad \text{and} \quad \ln u < \frac{x^2}{2} + d - d v + d \ln v
$$

and draw again otherwise.
For $\alpha < 1$, it draws $g \sim \text{Gamma}(\alpha + 1)$ and returns $g \, u^{1/\alpha}$.
The Bayesian's parameters are always at least 1, so it only takes the first path.

### The Pure A/B Tester: Test, Then Commit

The A/B tester runs a fixed test and then stops learning.
For the first $mK$ rounds it pulls the machines in turn, $a_t = (t - 1) \bmod K$, so each gets exactly $m = 30$ pulls.
That is 150 rounds on the default floor.
Then it commits to the machine with the best observed rate and plays it for the rest of the night:

$$
a_t = \arg\max_i \hat{p}_i \quad \text{for every } t > mK
$$

`Policy.ABTest` holds this as a phase: `:exploring`, then `{:choosing, leaders}`, then `{:committed, machine}`.
The test's last observation names the leaders, the machines tied for the best observed rate.
The next pull picks one of them at random and commits to it.

The test's cost is fixed.
It pulls every machine $m$ times whatever it sees, so its regret during the test is exactly

$$
m \sum_i \Delta_i = 30 \times 1.15 = \$34.50
$$

After the test, its regret depends only on whether it committed correctly.
If it picked the best machine, regret stays flat at \$34.50.
If it picked machine $j$, it adds $\Delta_j$ every round for the remaining $T - mK = 850$ rounds.
Committing to Cherry Bomb by mistake costs $850 \times 0.17 = \$144.50$ more.

Thirty pulls do not always find the best machine.
With $S_{\text{bell}} \sim \text{Binomial}(30, 0.55)$ and $S_{\text{cherry}} \sim \text{Binomial}(30, 0.38)$, an exact sum over both distributions gives the two ways to lose:

- Cherry Bomb pays strictly more often than the Golden Bell with probability 0.072.
- The two tie with probability 0.043.

A tie is settled at random, so half the ties go to Cherry Bomb.
Against the Golden Bell alone, Cherry Bomb wins the test with probability $0.072 + 0.043 / 2 \approx 0.093$.

The A/B tester never reacts when the house changes the odds.
After a change it pays its committed machine's new gap every round until the night ends.

### The Goldfish: Discounted Thompson Sampling

The other four gamblers assume the rates never change, so a pull from round 10 counts as much as one from round 900.
The Goldfish drops that assumption.
It is the Bayesian with a fading memory, after Raj and Kalyani's discounted Thompson sampling (2017).
Every round, before adding the new pull, it multiplies all of its counts by a discount $\gamma$:

$$
S_i \leftarrow \gamma S_i + \mathbb{1}[a_t = i] \, X_{i,t}
\qquad
F_i \leftarrow \gamma F_i + \mathbb{1}[a_t = i] \, (1 - X_{i,t})
$$

It then plays exactly as the Bayesian does, drawing $\theta_i \sim \text{Beta}(1 + S_i, 1 + F_i)$ and playing the highest.
`Policy.DiscountedThompson` holds the faded counts, and `Floor.new/2` sets $\gamma = 0.995$.

The faded counts across all machines add up to at most $1 / (1 - \gamma) = 200$, so the Goldfish's beliefs rest on roughly its last 200 rounds.
A machine left alone keeps $\gamma^k$ of its evidence after $k$ rounds: 37% after 200.
Its beliefs drift back toward the uniform prior, so it never becomes too sure to try a machine again.
That is the point after the odds change, and the cost on a steady floor, where it keeps re-checking machines it has already ruled out.
Section 5.6 shows how the choice of $\gamma$ trades the two off; 0.995 is the best of the values tried after an odds change.

## Simulation

### Method

`dev/willies/simulate.exs` plays nights through the same `Floor.step/1` the demonstration runs.
Night $n$ uses seed $n$, so the output is the same on every run.
Each night records every gambler's regret every 10 rounds.
There are four sets of runs:

- 2,000 steady nights of 1,000 rounds (Sections 5.2 and 5.3).
- 2,000 nights with the odds changed after round 500 (Section 5.5).
  These use the same seeds, so their first 500 rounds are identical to the steady nights', which makes the two a paired comparison.
- 500 steady nights of 10,000 rounds (Section 5.4).
- 500 nights of each scenario for each setting in the tuning sweeps (Section 5.6), with every other setting at its default.

The standard error of a mean over 2,000 nights, its standard deviation divided by the square root of 2,000, is at most \$1.14.

### A Steady Floor

On a steady floor the Bayesian has the lowest regret at every round past the first hundred (Figure 3).
Its curve flattens as its beliefs narrow.

![Mean regret by round over 2,000 nights on a steady floor.](figures/regret.pdf){width=92%}

The Greedy One's mean, \$45.40, sits well above its median, \$29.19, and one night in ten costs more than \$90.
Random rounds account for about \$23 of the mean (Section 4.1); Section 5.3 shows where the rest goes.

The Optimist loses the most on average, \$85.53, though it varies least from night to night.
Its bonus keeps it exploring (Figure 1).
At $n = 1000$, a machine pulled 100 times still carries a bonus of 0.37, more than twice Cherry Bomb's gap of 0.17.
The result sits far below the Auer bound of \$863, and the curve is still bending; Section 5.4 follows it further.

The A/B tester's median is exactly \$34.50, the cost of its test.
Its mean is higher because some nights it commits to the wrong machine and adds a straight line for the rest of the night.

The Goldfish lands in between, at \$64.29.
Its fading memory costs it about \$37 against the Bayesian, the rule it otherwise copies.

| Gambler | Mean | SD | 10th Pct. | Median | 90th Pct. |
|---|---|---|---|---|---|
| *Steady floor* | | | | | |
| The Greedy One | 45.40 | 38.04 | 22.96 | 29.19 | 90.60 |
| The Optimist | 85.53 | 10.96 | 71.56 | 85.02 | 100.21 |
| The Bayesian | 27.06 | 10.81 | 16.45 | 25.15 | 39.24 |
| The Pure A/B Tester | 51.67 | 49.43 | 34.50 | 34.50 | 179.00 |
| The Goldfish | 64.29 | 10.20 | 52.21 | 63.30 | 78.06 |
| *Odds change at round 500* | | | | | |
| The Greedy One | 150.29 | 45.98 | 98.37 | 145.31 | 210.53 |
| The Optimist | 98.63 | 14.75 | 80.83 | 97.60 | 118.28 |
| The Bayesian | 119.52 | 36.30 | 77.57 | 112.13 | 174.12 |
| The Pure A/B Tester | 183.25 | 50.87 | 119.50 | 199.50 | 239.50 |
| The Goldfish | 88.18 | 14.29 | 71.06 | 87.07 | 106.48 |

Table: Regret in dollars after 1,000 rounds, over 2,000 nights per scenario.

Table 3 shows where the A/B tester committed.
It chose the Golden Bell on 88.9% of nights and Cherry Bomb on 9.5%.
The exact calculation in Section 4.4 gives 9.3% for Cherry Bomb against the Golden Bell alone, in line with the simulation.

| Committed To | Nights | Share |
|---|---|---|
| Golden Bell | 1,778 | 88.9% |
| Cherry Bomb | 189 | 9.5% |
| Diamond Mine | 30 | 1.5% |
| Lucky Sevens | 2 | 0.1% |
| Lemon Drop | 1 | 0.05% |

Table: The machine the A/B tester committed to, over 2,000 steady nights.

### Where the Regret Comes From

On a steady floor, regret is exactly gaps times pulls (Section 3.1).
Figure 4 splits each gambler's mean regret by the machine whose pulls cost it.

![Mean regret after 1,000 steady rounds, split by machine.
The Golden Bell costs nothing and does not appear.](figures/contributions.pdf){width=92%}

The Greedy One's random rounds pull each machine about 20 times a night.
It pulls Lucky Sevens 27 times and Lemon Drop 23, close to that.
It pulls Cherry Bomb 96 times and Diamond Mine 43.
The extra pulls are greedy rounds spent on the two machines whose observed rates can pass the Golden Bell's, and Cherry Bomb's \$16.40 is the largest single cost.

The Optimist's regret is spread almost evenly, from \$18.67 on Lemon Drop to \$23.75 on Cherry Bomb.
It pulls Cherry Bomb 140 times, but it also pulls Lemon Drop 46 times, a machine the other gamblers rule out quickly.
The bonus keeps every machine in play, the worst ones included.

The Bayesian pulls the Golden Bell 887 times out of 1,000, more than any other gambler, and every machine costs it under \$9.

### A Longer Night

Figure 5 follows a steady floor for 10,000 rounds on logarithmic axes.
A line growing in proportion to $T$ rises with slope 1 there; a line growing with $\ln T$ flattens.

![Mean regret by round over 500 steady nights of 10,000 rounds, on logarithmic axes.](figures/regret-long.pdf){width=92%}

The Greedy One and the Goldfish rise with slope 1: their exploration never stops, so their regret is linear.
The A/B tester's mean does too, carried by the nights it committed wrongly, though its median stays at \$34.50.
The Optimist's curve flattens, and it overtakes the Greedy One at round 6,720.
The Bayesian's flattens most.

Table 4 compares how much regret each gambler adds as the night grows from 1,000 to 10,000 rounds with the Lai–Robbins rate.
Only the Bayesian adds less than the bound's \$17.37.
That does not break the bound, which is about the limit as $T$ grows and allows less growth over any finite stretch.

| Gambler | Round 1,000 | Round 10,000 | Added |
|---|---|---|---|
| The Greedy One | 46.69 | 256.01 | 209.32 |
| The Optimist | 84.93 | 200.63 | 115.70 |
| The Bayesian | 25.77 | 39.32 | 13.55 |
| The Pure A/B Tester | 54.65 | 267.95 | 213.30 |
| The Goldfish | 63.73 | 560.58 | 496.85 |

Table: Mean regret in dollars over 500 steady nights of 10,000 rounds.
The Lai–Robbins rate for the same stretch is \$17.37.

### When the Odds Change

When the odds rotate at round 500, the ranking changes (Figure 6).
The Goldfish finishes lowest and the Optimist second, while the Bayesian falls from first to third.
The other four gamblers never forget: each assumes the rates never change, so every pull before the change still counts as evidence afterward.

![Mean regret by round over 2,000 nights, with the rates rotated after round 500.](figures/regret-shift.pdf){width=92%}

Regret added after the change, from the means at rounds 500 and 1,000:

- The Optimist, \$41: its bonus keeps every machine in play, so it finds the new best machine fastest.
- The Goldfish, \$51: its old evidence fades within a few hundred rounds.
  It finishes lowest because it reached the change with \$20 less regret than the Optimist.
- The Bayesian, \$96: five hundred rounds leave a narrow, confident belief about the old best machine, and it takes many losing pulls to move.
- The Greedy One, \$120: only its random rounds bring it to the new best machine.
- The A/B tester, \$142: it never moves.

The A/B tester's number matches a direct calculation.
On most nights it is committed to the Golden Bell, which takes one of the other four rates at random, an average gap of 0.29.
Over 500 rounds that is about \$144.

### Tuning

Three of the gamblers have one setting each.
Figure 7 shows final regret for a range of values on both kinds of floor, with every other setting at its default.

![Mean regret after 1,000 rounds against each gambler's setting, over 500 nights per point.
Solid lines are a steady floor; dashed lines have the odds changed at round 500.](figures/sweeps.pdf){width=100%}

The Greedy One does best on a steady floor at $\varepsilon$ between 0.05 and 0.1, about \$47.
Less exploration lets it settle on the wrong machine; more pays the random-round cost too often.
After an odds change, $\varepsilon$ barely matters: every value costs between \$148 and \$162.

The A/B tester shows the classic tradeoff.
A short test commits wrongly too often: \$102 at $m = 5$.
A long test costs too much in itself: \$139 at $m = 120$.
The steady floor's best is $m = 20$ to $30$, about \$55.
After an odds change, a longer test only delays a commitment that will go stale, so regret rises with $m$.

The Goldfish's memory, $1 / (1 - \gamma)$, sets which floor it is built for.
On a steady floor longer is always better: \$187 with a 10-round memory, \$35 with 1,000, close to the Bayesian's \$27.
After an odds change the best memory is 200 rounds, at \$87.
A longer memory holds on to the old rates, and a shorter one never learns the new ones well.

### Side by Side

| Gambler | How It Explores | Regret Grows | After the Odds Change |
|---|---|---|---|
| The Greedy One | A fixed 10% of rounds at random | Linearly, at least \$0.023 per round | Recovers slowly, through its random rounds |
| The Optimist | A bonus that shrinks with pulls | Logarithmically, but slowly at first | Adds the least; it never stops exploring |
| The Bayesian | Draws from its beliefs | Logarithmically, near the Lai–Robbins rate | Recovers slowly; old beliefs are narrow and confident |
| The Pure A/B Tester | A fixed test of 30 pulls per machine | A fixed \$34.50, plus a straight line if it committed wrongly | Never recovers |
| The Goldfish | Draws from beliefs that fade | Linearly, since its beliefs never settle | Finishes lowest; it forgets the old rates |

Table: The five policies compared.

## Limitations

Every result here comes from one floor: five Bernoulli machines with the rates in Table 1.
Its smallest gap, 0.17, is wide; closer rates would make every policy's job harder and could change the ranking.

The only change tested is a single rotation of the rates at round 500.
Gradual drift, repeated changes, or a change that leaves the best machine in place were not simulated.
The Goldfish's memory of 200 rounds was chosen from the same odds-change sweep it is then judged on, so its lead in that scenario is a best case.
Discounted Thompson sampling is one of several policies built for changing rates; sliding-window UCB and policies that detect a change and restart are others.

Each policy runs at one setting in Sections 5.2 to 5.5.
The sweeps vary one setting at a time with the others at their defaults, over 500 nights per point.

Regret here is pseudo-regret, measured against the true rates.
Realized winnings vary more from night to night than Table 2 suggests.

## Reproducibility

Every draw takes a random state and returns the next one; nothing reads a global generator.
`Draw.seed/1` starts the state from an integer with Erlang's `exsss` algorithm.
The night number on screen is that seed, so the same night number with the same clicks replays the same night exactly.

Within a round, draws happen in a fixed order.
First comes one outcome per machine, in machine order.
Then each gambler takes the draws its rule needs, in seating order: the Greedy One's coin flip and any random pick, the Bayesian's and the Goldfish's Beta guesses, and any random tie-break.
Because the gamblers share one random state, a change to one gambler's draws shifts the luck of those seated after it.

The simulation writes its results as CSV files under `figures/data/` next to this paper.
The figures are pgfplots sources under `figures/` that read those files.

## References {.unnumbered}

- Agrawal, S., and Goyal, N. (2012).
  Analysis of Thompson Sampling for the Multi-Armed Bandit Problem.
  *Proceedings of the 25th Annual Conference on Learning Theory (COLT)*.
- Auer, P., Cesa-Bianchi, N., and Fischer, P. (2002).
  Finite-Time Analysis of the Multiarmed Bandit Problem.
  *Machine Learning*, 47, 235–256.
- Lai, T. L., and Robbins, H. (1985).
  Asymptotically Efficient Adaptive Allocation Rules.
  *Advances in Applied Mathematics*, 6(1), 4–22.
- Marsaglia, G., and Tsang, W. W. (2000).
  A Simple Method for Generating Gamma Variables.
  *ACM Transactions on Mathematical Software*, 26(3), 363–372.
- Raj, V., and Kalyani, S. (2017).
  Taming Non-Stationary Bandits: A Bayesian Approach.
  arXiv:1707.09727.
- Thompson, W. R. (1933).
  On the Likelihood That One Unknown Probability Exceeds Another in View of the Evidence of Two Samples.
  *Biometrika*, 25(3/4), 285–294.
