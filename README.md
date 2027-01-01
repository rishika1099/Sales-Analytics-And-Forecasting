# SalesScope

**Subject**  Programming for Data Science (R and Shiny)

**Concepts**  Linear regression, seasonal features, holdout evaluation and heatmaps

Compare product revenue, inspect a sales heatmap and backtest linear or seasonal forecasts.

**[Launch the interactive dashboard](https://rishika1099.github.io/Sales-Analytics-And-Forecasting/)** · [Sample CSV](sample.csv) · [Shiny source](app/app.R)

![SalesScope with synthetic sample data](dashboard.png)

## Workflow and architecture

```mermaid
flowchart TD
    N0["Monthly product sales"] --> N1["Multiply units by price"] --> N2["Rank products by revenue"] --> N3["Six-month heatmap"]
    N1 --> N4["Split months chronologically"] --> N5["Fit linear or seasonal model"] --> N6["Compare predictions with holdout"]
    N4 --> N7["Recent actual revenue"] --> N6
```

## Explore your data

Start with the built-in example, then choose **Upload CSV** to replace it. Use a UTF-8 file with a header, up to 5,000 rows and 1 MB. Download the filtered report with **Export CSV**. Reset restores the sample.

\`\`\`csv
month,product,units,price
\`\`\`

Use YYYY-MM, one currency and nonnegative values. Supply six consecutive months per selected product, or 18 for seasonality. Missing months must be explicitly recorded as zero when appropriate. Revenue is units multiplied by price. The heatmap ranks products by all-time revenue and shows their latest six months. The holdout covers the last quarter of the sample, capped at six months. Predictions in that period use only prior rows. Future forecasts refit on all months. The seasonal model adds annual sine and cosine terms to a linear trend. These simple projections have no prediction intervals.

## Run and test

From the project root with R 4.3 or newer, install the packages and launch the app.

\`\`\`r
install.packages(c("shiny", "shinylive"))
shiny::runApp("app")
\`\`\`

Run \`Rscript test.R\` for model, input and reactive server checks. Run \`Rscript build.R\` to export the web app into \`site/\`. Publish the contents of that directory to the root of the \`gh-pages\` branch, including \`.nojekyll\`.

The GitHub Pages version uses [Shinylive](https://github.com/posit-dev/r-shinylive) and webR to run R in the browser. First load downloads the runtime. CSV analysis takes place on the device. Local Shiny sessions process data on the machine running R.

Created as an applied extension of Programming for Data Science coursework. All bundled examples are synthetic.
