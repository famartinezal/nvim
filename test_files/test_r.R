# Test R file for hover functionality
# Position cursor on words like 'mean', 'length', 'data.frame', 'lm' and press K

# Test hover on these R functions and objects:
data <- c(1, 2, 3, 4, 5)
average <- mean(data)  # hover on 'mean'
size <- length(data)   # hover on 'length'

# Create a data frame
df <- data.frame(x = 1:5, y = 6:10)  # hover on 'data.frame'

# Fit a linear model
model <- lm(y ~ x, data = df)  # hover on 'lm'

# Summary statistics
summary_stats <- summary(model)  # hover on 'summary'

# Plot the data
plot(df$x, df$y)  # hover on 'plot'

# Test some common functions
result <- sits_tuning  # hover on 'sits_tuning' (should show fallback)