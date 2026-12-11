# 02 - A first look at the features 
# Before fitting: how does each feature differ between the class?
# Input: (math455/data/features.csv)
# Output: figures in math455/figures

# -- Import library & default parameters --
library(tidyverse)

class_levels  <- c('16QAM', '8PSK', 'BPSK', 'GFSK', 'NOISE', 'QPSK')
feature_names <- c('peak_x2', 'peak_x4', 'peak_x8', 'amp_sd', 'phase_sd', 'freq_sd', 'flatness')

# mutate(class = factor(class, levels = class_levels)) replaces the class column with a factor.
features <- read_csv('/Users/Public/Documents/research/math455/data/features.csv',
                     show_col_types = FALSE) %>% mutate(class = factor(class, levels = class_levels))

# Long format for ggplot:: one row per (frame, feature).
# pivot_longer() reshapes the data from features, into long format. Basically only have 2 columns 
# features (e.g. peak_x2, peak_x4, etc.) and values (e.g., 0.249, 0.241, etc.). 
long <- features %>%
  pivot_longer(all_of(feature_names), names_to = 'feature', values_to = 'value') %>%
  mutate(feature = factor(feature, levels = feature_names))


dir.create('/Users/Public/Documents/research/math455/figures', showWarnings = FALSE)
http://127.0.0.1:24467/graphics/0071d943-cd72-467f-aae6-cfd240edb495.png
# -- Main (Boxplots) -- 
# One panel per feature, one box per class. 
gp <- ggplot(long, aes(x = class, y = value, fill = class)) + 
  geom_boxplot(outliner.size = 0.3) + 
  facet_wrap(~ feature, scales = 'free_y', nrow = 2) +
  labs(x = NULL, y = NULL, title = "The 7 features by class") +
  theme_bw() +
  theme(legend.position = 'none', axis.text.x = element_text(angle = 45, hjust = 1))
plot(gp)
ggsave('/Users/Public/Documents/research/math455/figures/02_boxplots.png', gp, width = 10, height = 5.5, dpi = 150)

# -- Correlation --
# Strongly correlated features; the lasso tends to keep only one of them.
round(cor(features %>% select(all_of(feature_names))), 2)







