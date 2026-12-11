# =============================================================================
# 14_figs_3_5_6.R
# Figures 3, 5 and 6 of the manuscript, redrawn in the style of Figures 4 and 7
# from the scored summaries only (no Stan fits).
#   Figure 3  coverage of the constant-rate Bayesian model and occuFP in the
#             three false-positive regimes; the four cells shared by all regimes
#             (p10 = 0.05, 0.20 x 10%, 30% of sites verified).
#   Figure 5  coverage of b1 against the share of sites verified under
#             structured confusion, four models (replaces 06, Figure 6).
#   Figure 6  bias and coverage of b1 across the intensity grid (replaces 06,
#             Figure 7), coverage with +/- 2 Monte Carlo standard errors.
# Heights match the frames of the figures in the manuscript .docx.
# Run with the COMPENDIUM ROOT as the working directory.
# =============================================================================
library(tidyverse)
library(patchwork)

summ_main <- readRDS(file.path("data", "fp_sim_summary.rds"))
summ_fix  <- readRDS(file.path("data", "fp_fix_summary.rds"))
summ_pc   <- readRDS(file.path("data", "fp_positive_control_summary.rds"))
summ_int  <- readRDS(file.path("data", "fp_intensity_summary.rds"))

theme_set(theme_minimal(base_size = 10) +
            theme(panel.grid.minor = element_blank(), legend.position = "top",
                  strip.text = element_text(face = "bold"),
                  plot.title = element_text(size = 10, face = "bold")))
ink <- "#52514e"
save_fig <- function(p, name, height) {
  ggsave(file.path("manuscript", "figures", paste0(name, ".png")), p,
         width = 7, height = height, dpi = 300, bg = "white")
  ggsave(file.path("manuscript", "figures", paste0(name, ".pdf")), p,
         width = 7, height = height)
}

# Figure 3 -----------------------------------------------------------------------
fw_cols <- c("Bayesian model (crywolf)" = "#52514e", "occuFP (unmarked)" = "#eb6834")
fw_shp  <- c("Bayesian model (crywolf)" = 16, "occuFP (unmarked)" = 17)
regimes <- c("Homogeneous", "Unstructured", "Structured confusion")

f3 <- summ_main |>
  filter(p10 %in% c(0.05, 0.20), coverage %in% c(0.1, 0.3)) |>
  mutate(regime = case_when(conf_effect > 0 ~ regimes[3],
                            beta_conc > 0 ~ regimes[2], TRUE ~ regimes[1])) |>
  transmute(regime, p10_stan = stan_p10_coverage95, p10_occufp = occufp_p10_coverage95,
            b1_stan = stan_b1_coverage95, b1_occufp = occufp_b1_coverage95) |>
  pivot_longer(-regime, names_to = c("param", "fw"), names_sep = "_") |>
  mutate(fw = if_else(fw == "stan", names(fw_cols)[1], names(fw_cols)[2]),
         regime = factor(regime, rev(regimes)),
         param = factor(param, c("p10", "b1"),
                        c("False*'-'*positive~rate~italic(p)[10]",
                          "Environmental~effect~beta[1]")),
         # each model on its own line inside the regime band (design of 11/12/2026)
         y = as.numeric(regime) + if_else(fw == names(fw_cols)[1], -0.17, 0.17))
# means of the four conditions of each regime, printed in a fixed column right of
# the axis so that they never sit on the points
f3_mean <- f3 |>
  summarise(value = mean(value), .by = c(regime, param, fw, y)) |>
  mutate(label = sprintf("%.2f", round(value + 1e-9, 2)))
# 0.95 +/- 2 Monte Carlo SE for 100 replicates (the structured conditions have
# 300, so their band would be narrower): coverages inside it are indistinguishable
# from nominal
mc_band <- 0.95 + c(-2, 2) * sqrt(0.95 * 0.05 / 100)

fig3 <- ggplot(f3, aes(value, y, colour = fw, shape = fw)) +
  annotate("rect", xmin = mc_band[1], xmax = min(1, mc_band[2]), ymin = -Inf,
           ymax = Inf, fill = "#e6e5e1") +
  geom_vline(xintercept = 0.95, linewidth = 0.4, colour = ink) +
  geom_point(size = 1.6, alpha = 0.5) +
  geom_point(data = f3_mean, size = 3.2) +
  geom_text(data = f3_mean, aes(x = 1.04, label = label), hjust = 0, size = 3,
            show.legend = FALSE) +
  facet_wrap(~param, labeller = label_parsed) +
  scale_colour_manual(values = fw_cols, name = NULL) +
  scale_shape_manual(values = fw_shp, name = NULL) +
  scale_x_continuous(breaks = seq(0, 1, 0.2), expand = expansion(add = c(0.02, 0))) +
  scale_y_continuous(breaks = seq_along(levels(f3$regime)), labels = levels(f3$regime)) +
  coord_cartesian(xlim = c(0, 1.13), clip = "off") +
  labs(x = "Coverage of the 95% interval", y = NULL) +
  theme(panel.grid.major.y = element_blank(), panel.spacing.x = unit(1.5, "lines"))
save_fig(fig3, "Fig3_coverage_regimes", 3.2)

# Figure 5 -----------------------------------------------------------------------
mod_cols <- c("Constant" = "#8c8b87", "Proxy of w" = "#eda100",
              "x" = "#2a78d6", "w" = "#1baf7a")
mod_shp  <- c("Constant" = 16, "Proxy of w" = 17, "x" = 15, "w" = 18)
mod_lab  <- c("Constant" = "Constant~italic(p)[10]",
              "Proxy of w" = "italic(p)[10] %~% proxy~of~italic(w)~(r == 0.7)",
              "x" = "italic(p)[10] %~% italic(x)~(occupancy~covariate)",
              "w" = "italic(p)[10] %~% italic(w)~(confusing~gradient)")
p10_lab <- \(p) sprintf("italic(p)[10] == '%.2f'", p)
is_conf <- \(d) d$conf_effect == 1.5 & d$conf_cor == 0.7

f5 <- bind_rows(
  Constant = filter(summ_main, is_conf(summ_main)) |>
    select(p10, coverage, cov95 = stan_b1_coverage95),
  x = filter(summ_fix, is_conf(summ_fix)) |>
    select(p10, coverage, cov95 = fixstan_b1_coverage95),
  `Proxy of w` = filter(summ_pc, proxy_cor == 0.7) |>
    select(p10, coverage, cov95 = fpcov_b1_cov95),
  w = filter(summ_pc, proxy_cor == 1) |>
    select(p10, coverage, cov95 = fpcov_b1_cov95),
  .id = "model") |>
  mutate(model = factor(model, names(mod_cols)), panel = p10_lab(p10))
f5_star <- filter(summ_fix, conf_cor == 1) |>
  transmute(coverage, cov95 = fixstan_b1_coverage95, panel = p10_lab(p10))

fig5 <- ggplot(f5, aes(coverage, cov95, colour = model, shape = model)) +
  geom_hline(yintercept = 0.95, linetype = "dashed", linewidth = 0.4, colour = ink) +
  geom_line(linewidth = 0.7) +
  geom_point(size = 2.4) +
  geom_point(data = f5_star, aes(coverage, cov95), inherit.aes = FALSE,
             shape = 8, size = 3, stroke = 0.9, colour = mod_cols[["x"]]) +
  facet_wrap(~panel, labeller = label_parsed) +
  scale_colour_manual(values = mod_cols, labels = scales::label_parse()(mod_lab),
                      name = NULL) +
  scale_shape_manual(values = mod_shp, labels = scales::label_parse()(mod_lab),
                     name = NULL) +
  scale_x_continuous(breaks = c(0.1, 0.3, 0.5, 0.7, 0.9), labels = scales::percent) +
  scale_y_continuous(limits = c(0, 1), breaks = seq(0, 1, 0.2)) +
  labs(x = "Sites verified", y = expression("Coverage of the 95% CrI of" ~ beta[1]),
       caption = expression("Asterisk:" ~ italic(p)[10] %~% italic(x) ~
                              "when cor(" * italic(w) * "," ~ italic(x) * ") = 1")) +
  guides(colour = guide_legend(nrow = 2), shape = guide_legend(nrow = 2))
save_fig(fig5, "Fig5_verification_models", 3.03)

# Figure 6 -----------------------------------------------------------------------
cor_cols <- c("0.3" = "#e9a15a", "0.7" = "#c0621b", "1" = "#6e3409")
cor_shp  <- c("0.3" = 16, "0.7" = 17, "1" = 15)
dodge6 <- position_dodge(width = 0.06)

f6 <- summ_int |>
  transmute(conf_effect, conf_cor = factor(conf_cor), bias = stan_b1_bias,
            cov = stan_b1_coverage95,
            lo = pmax(0, cov - 2 * b1_cov_mcse), hi = pmin(1, cov + 2 * b1_cov_mcse))
cor_scales <- list(
  scale_colour_manual(values = cor_cols, name = expression("cor(" * italic(w) * "," ~ italic(x) * ")")),
  scale_shape_manual(values = cor_shp, name = expression("cor(" * italic(w) * "," ~ italic(x) * ")")),
  scale_x_continuous(breaks = c(0.25, 0.5, 1, 1.5)))
xlab6 <- expression("Effect of the confusing gradient" ~ italic(w) ~ "on logit(" * italic(p)[10] * ")," ~ gamma[FP])

p6a <- ggplot(f6, aes(conf_effect, bias, colour = conf_cor, shape = conf_cor)) +
  geom_hline(yintercept = 0, linetype = "dashed", linewidth = 0.4, colour = ink) +
  geom_line(linewidth = 0.7, position = dodge6) +
  geom_point(size = 2.4, position = dodge6) +
  cor_scales + labs(x = NULL, y = expression("Bias of" ~ beta[1]), tag = "a")
p6b <- ggplot(f6, aes(conf_effect, cov, colour = conf_cor, shape = conf_cor)) +
  geom_hline(yintercept = 0.95, linetype = "dashed", linewidth = 0.4, colour = ink) +
  geom_linerange(aes(ymin = lo, ymax = hi), linewidth = 0.5, position = dodge6,
                 show.legend = FALSE) +
  geom_line(linewidth = 0.7, position = dodge6) +
  geom_point(size = 2.4, position = dodge6) +
  cor_scales + scale_y_continuous(limits = c(0, 1)) +
  labs(x = NULL, y = expression("Coverage of the 95% CrI of" ~ beta[1]), tag = "b")

fig6 <- (p6a + p6b) / wrap_elements(grid::textGrob(xlab6, gp = grid::gpar(fontsize = 10))) +
  plot_layout(heights = c(1, 0.06), guides = "collect") &
  theme(legend.position = "top", plot.tag = element_text(face = "bold"))
save_fig(fig6, "Fig6_confusion_intensity", 3.5)

message("Figures 3, 5 and 6 written to manuscript/figures/")
