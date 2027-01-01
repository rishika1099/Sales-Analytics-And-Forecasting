library(shiny)
options(scipen = 10)
fmt <- function(x) format(round(x, 1), big.mark = ",", trim = TRUE, scientific = FALSE)
pct <- function(x) sprintf("%.0f%%", x * 100)
esc <- function(x) as.character(htmltools::htmlEscape(as.character(x)))

parse_data <- function(text) {
  if (!nzchar(trimws(text))) stop("Select a CSV with a header and at least one row.")
  d <- read.csv(text = text, stringsAsFactors = FALSE, check.names = FALSE,
                colClasses = "character", na.strings = c("", "NA"), strip.white = TRUE)
  names(d) <- tolower(trimws(names(d)))
  if (anyDuplicated(names(d))) stop("Each column needs a unique name.")
  if (!all(fields %in% names(d))) stop(paste("Required columns:", paste(fields, collapse = ", ")))
  if (!nrow(d) || nrow(d) > 5000) stop("Use 1 to 5,000 data rows.")
  d <- d[fields]
  for (key in fields) {
    d[[key]] <- trimws(d[[key]])
    if (key %in% numeric_fields) {
      v <- suppressWarnings(as.numeric(d[[key]]))
      if (any(!is.na(d[[key]]) & !is.finite(v))) stop(paste("Check numeric values in", key))
      d[[key]] <- v
    }
    if (!(key %in% optional) && any(is.na(d[[key]]) | d[[key]] == "")) stop(paste("Missing values in", key))
    if (any(nchar(d[[key]]) > 500, na.rm = TRUE)) stop("Limit each field to 500 characters.")
  }
  check_data(d)
}

csv_text <- function(d) {
  for (key in names(d)) if (is.character(d[[key]])) {
    d[[key]] <- sub("^([[:space:]]*[=+@-])", "'\\1", d[[key]])
  }
  paste(capture.output(write.csv(d, row.names = FALSE, na = "")), collapse = "\n")
}

# SVG charts keep text and curves sharp at different display sizes.
chart <- function(labels, values, second = NULL, line = FALSE, hide = FALSE) {
  n <- length(values)
  all <- c(values, second)
  if (!any(is.finite(all))) return(p("No readings to chart."))
  bounds <- range(c(if (!line) 0, all), finite = TRUE)
  if (diff(bounds) == 0) bounds <- bounds + c(-1, 1)
  ticks <- pretty(bounds, n = 4)
  y <- function(v) 218 - 185 * (v - min(ticks)) / diff(range(ticks))
  x <- 78 + (seq_len(n) - .5) * 600 / n
  svg <- '<svg role="img" aria-label="Chart of filtered results, with details in the report" viewBox="0 0 700 265" width="100%">'
  for (v in ticks) svg <- c(svg, sprintf('<path d="M78 %fH680" stroke="#e4e9ef"/><text x="69" y="%f" text-anchor="end">%s</text>', y(v), y(v)+5, esc(fmt(v))))
  for (i in unique(round(seq(1, n, length.out = min(n, if (hide) 5 else 7))))) {
    svg <- c(svg, sprintf('<text text-anchor="middle" x="%f" y="248">%s</text>', x[i], esc(substr(labels[i],1,10))))
  }
  series <- function(v, color, isline) {
    if (is.null(v)) return("")
    idx <- which(is.finite(v))
    if (!length(idx)) return("")
    tip <- esc(paste(labels[idx], fmt(v[idx])))
    if (!isline) {
      w <- min(55, 410/n)
      return(sprintf('<rect x="%f" y="%f" width="%f" height="%f" rx="4" fill="%s"><title>%s</title></rect>', x[idx]-w/2, pmin(y(v[idx]),y(0)), w, abs(y(v[idx])-y(0)),color,tip))
    }
    seg <- idx[idx > 1 & (idx-1) %in% idx]
    paths <- if (length(seg)) sprintf('<path d="M%f %fL%f %f" stroke="%s" stroke-width="3" fill="none"/>', x[seg-1],y(v[seg-1]),x[seg],y(v[seg]),color)
    c(paths, sprintf('<circle cx="%f" cy="%f" r="%f" fill="%s"><title>%s</title></circle>',x[idx],y(v[idx]),if(n>100) 2 else 4,color,tip))
  }
  HTML(paste(c(svg,series(values,"var(--accent)",line),series(second,"#dc742f",TRUE),"</svg>"),collapse=""))
}
metrics <- function(...) {
  vals <- list(...)
  div(class="metrics", lapply(names(vals),function(key) div(class="metric",span(key),strong(vals[[key]]))))
}
panel <- function(title, ...) div(class="panel",h3(title),...)
grid_table <- function(d) {
  div(class="scroll",tags$table(tags$thead(tags$tr(lapply(names(d),tags$th))),
    tags$tbody(lapply(seq_len(min(12,nrow(d))),function(i)
      tags$tr(lapply(d,function(v) tags$td(if(is.na(v[i])) "Missing" else if(is.numeric(v)) fmt(v[i]) else as.character(v[i]))))))))
}
report_link <- function(d, label, filename) {
  tags$a(class="action",download=filename,href=paste0("data:text/csv;charset=utf-8,",utils::URLencode(enc2utf8(csv_text(d)),reserved=TRUE)),label)
}


slug <- "Sales-Analytics-And-Forecasting"
brand <- "SalesScope"
accent <- "#1761af"
headline <- "Sales and forecasts"
subtitle <- "Track revenue, compare products and test a forecast against recent sales."
fields <- c("month","product","units","price")
numeric_fields <- c("units","price")
optional <- character()
schema <- "Include month (YYYY-MM), product, units and unit price. Use one currency and at least six consecutive months."
set.seed(120)
example <- expand.grid(product=c("Desk lamp","Notebook","Pen set","Tote bag"),month=format(seq(as.Date("2024-01-01"),by="month",length.out=30),"%Y-%m"),stringsAsFactors=FALSE)
example <- example[c("month","product")]
example$units <- round(rep(c(120,260,190,150),30)+rep(1:30*4,each=4)+45*sin(rep(1:30,each=4)*pi/6)+rnorm(120,0,15))
example$price <- rep(c(35,12,18,22),30)
check_data <- function(d) {
  if(any(!grepl("^[0-9]{4}-(0[1-9]|1[012])$",d$month))) stop("Use YYYY-MM for every month.")
  if(any(d$units<0 | d$price<0) || any(!is.finite(d$units*d$price))) stop("Use nonnegative units and prices.")
  d
}
controls <- tagList(selectInput("product","Product","All",selectize=FALSE),
 selectInput("horizon","Forecast horizon",c("3 months"="3","6 months"="6","12 months"="12"),selectize=FALSE),
 selectInput("method","Model",c("Linear trend","Seasonal trend"),selectize=FALSE))
extra_server <- function(input,output,session,data) {
 observeEvent(data(),updateSelectInput(session,"product",choices=c("All",unique(data()$product)),selected="All"))
}
reset_inputs <- function(session) {
 updateSelectInput(session,"product",selected="All")
 updateSelectInput(session,"horizon",selected="3")
 updateSelectInput(session,"method",selected="Linear trend")
}
analyze <- function(d,input) {
 req(input$product,input$method,input$horizon)
 if(input$product!="All") d <- d[d$product==input$product,]
 d$revenue <- d$units*d$price
 sales <- tapply(d$revenue,d$month,sum)
 n <- length(sales)
 seasonal <- input$method=="Seasonal trend"
 if(n<6 || (seasonal && n<18)) stop("Use at least six consecutive months, or 18 for seasonality.")
 horizon <- as.integer(input$horizon)
 months <- format(seq(as.Date(paste0(names(sales)[1],"-01")),by="month",length.out=n+horizon),"%Y-%m")
 if(!identical(months[1:n],names(sales))) stop("Provide consecutive months. Include zero sales for empty months.")
 df <- data.frame(month=months,t=seq_along(months),actual=c(as.numeric(sales),rep(NA,horizon)))
 predict_from <- function(k) {
   form <- if(seasonal) actual~t+sin(t*pi/6)+cos(t*pi/6) else actual~t
   fit <- lm(form,data=df[seq_len(k),])
   pmax(0,predict(fit,newdata=df))
 }
 hold <- min(6,floor(n/4))
 test <- (n-hold+1):n
 df$predicted <- predict_from(n)
 df$predicted[test] <- predict_from(n-hold)[test]
 df$period <- c(rep("Fitted",n-hold),rep("Holdout",hold),rep("Forecast",horizon))
 error <- mean(abs(df$actual[test]-df$predicted[test]))
 by_product <- sort(tapply(d$revenue,d$product,sum),decreasing=TRUE)
 idx <- tail(seq_len(n+horizon),24)
 tiles <- lapply(seq_len(min(8,length(by_product))),function(i){
    dd <- d[d$product==names(by_product)[i],]
    v <- tapply(dd$revenue,dd$month,sum)[tail(names(sales),6)]
    tags$tr(tags$td(names(by_product)[i]),lapply(as.numeric(v),function(a)tags$td(style=if(!is.na(a)) sprintf("background:rgba(23,97,175,%.2f)",.4*a/max(1,sales)) else "",if(is.na(a)) "N/A" else fmt(a))))
 })
 heat <- div(class="scroll",tags$table(tags$thead(tags$tr(lapply(c("Product",tail(names(sales),6)),tags$th))),tags$tbody(tiles)))
 list(top=metrics(Revenue=fmt(sum(sales)),"Next month"=fmt(df$predicted[n+1]),"Holdout MAE"=fmt(error)),
      title="Monthly revenue",graphic=tagList(chart(months[idx],df$actual[idx],df$predicted[idx],TRUE,TRUE),
      p(class="note",paste("Blue is actual. Orange shows fitted values, the last",hold,"months predicted from earlier data, then future estimates from all history.")),
      tags$hr(),h3("Product revenue · last six months"),heat),
      caption=paste("Top seller by total revenue:",names(by_product)[1],"· Darker cells indicate higher revenue."),
      table_title="Forecast report",rows=df[nrow(df):1,])
}


css <- r"---(body{margin:0;background:#f3f5f8;color:#17263e;font:15px/1.5 system-ui,sans-serif}
.container-fluid{padding:0}.wrap{max-width:1300px;padding:0 4%;margin:auto}
.mast{background:#102039;color:white}.top,.brand,.intro,.links,.rowhead,.foot{display:flex;align-items:center;justify-content:space-between;gap:12px}
.top{height:72px}.top a{color:white;font-size:14px}.brand{font-size:23px;font-weight:750;letter-spacing:-1px}
.logo{background:var(--accent);border-radius:10px;display:grid;place-items:center;width:39px;height:39px}
.intro{margin:30px 0 24px}h1{font-size:clamp(28px,3vw,42px);letter-spacing:-1.6px;font-weight:700;margin:0 0 7px}
p{margin:0;color:#52657b}h3{font-size:18px;letter-spacing:-.4px;font-weight:650;margin:0 0 16px}
.chip{background:white;border:1px solid #dae2eb;border-radius:40px;padding:7px 15px;font-size:13px;font-weight:600;max-width:230px;overflow-wrap:anywhere}
.chip:before{content:"";display:inline-block;border-radius:50%;width:9px;height:9px;background:var(--accent);margin-right:7px}
.layout{display:grid;grid-template-columns:263px minmax(0,1fr);gap:22px;align-items:start}
aside,.metric,.panel{background:white;border-radius:16px;padding:22px;border:1px solid #dfe5eb;box-shadow:0 2px 3px #152f5804}
.metrics{display:grid;grid-template-columns:repeat(3,1fr);gap:14px}.metric{padding:19px 20px}.metric span{font-size:14px;color:#516179;font-weight:500}
strong{display:block;font-size:clamp(22px,2.3vw,34px);font-weight:670;letter-spacing:-1px;overflow-wrap:anywhere}.metric:first-child{background:var(--accent);color:white}.metric:first-child span{color:white}
.panel{margin-top:17px}.panel:first-child{margin-top:0}.action,.btn{color:white;background:var(--accent);display:inline-block;font-size:14px;font-weight:600;border-radius:9px;padding:10px 15px;border:0;cursor:pointer;margin:0;text-align:center}
.action:hover,.action:focus,.btn:hover{color:white;filter:brightness(.9);text-decoration:none}
.upload{position:relative;width:100%;overflow:hidden}.upload input{position:absolute;inset:0;opacity:0;width:100%;cursor:pointer}.upload:focus-within{outline:3px solid #f80}
.links{margin:10px 0 14px}.links a{background:none;color:var(--accent);font-weight:600;padding:3px 0;font-size:14px}
.note,.notice,.foot{font-size:13px;color:#56697f;overflow-wrap:anywhere}.notice{border-top:1px solid #e2e8ef;padding-top:15px;margin-top:20px}
label{font-weight:550;font-size:14px}.form-control{border:1px solid #cfd8e2;border-radius:7px;box-shadow:none;height:38px}
svg text{font:14px system-ui;fill:#52657b}main svg{max-height:360px}.rowhead{margin-bottom:12px}.rowhead h3{margin:0}
.scroll{overflow:auto;margin:0 -8px 10px}table{width:100%;font-size:14px}td,th{padding:11px;border-bottom:1px solid #e9edf3;overflow-wrap:anywhere;min-width:82px}th{color:#516179;background:#f5f7fa;font-size:13px;text-transform:capitalize}.foot{padding:25px 0 35px}.help-block{font-size:13px}
@media(max-width:800px){.layout{grid-template-columns:minmax(0,1fr);gap:14px}.intro{display:block;margin:20px 0}.chip{display:inline-block;margin-top:10px}.metrics{gap:6px}.metric{padding:12px 8px}.metric span{font-size:12px}.metric strong{font-size:20px}.panel,aside{padding:16px}.foot{font-size:11px}.top{height:62px}svg text{font-size:20px}.panel svg{min-width:540px}.panel{overflow:auto}.brand{font-size:21px}.rowhead .action{white-space:nowrap}}
)---"
script <- r"---(document.addEventListener("change",async e=>{
 if(e.target.id!=="localcsv")return;
 const f=e.target.files[0];if(!f)return;
 e.target.value="";
 let msg;
 try{msg=f.size>1000000?{error:"File exceeds 1 MB."}:{name:f.name,text:await f.text()}}
 catch{msg={error:"Unable to read file."}}
 Shiny.setInputValue("upload",msg,{priority:"event"})
});

)---"
ui <- fluidPage(
  tags$head(tags$title(brand), tags$style(HTML(paste0(":root{--accent:",accent,"}",css))),tags$script(HTML(script))),
  div(class="mast", div(class="wrap top",
    div(class="brand",span(class="logo",HTML('<svg viewBox="0 0 32 32" width="28" fill="none" stroke="white" stroke-width="3.5" stroke-linecap="round"><path d="M6 23V16M16 23V6M26 23V11"/></svg>')),brand),
    tags$a(href=paste0("https://github.com/rishika1099/",slug),target="_blank","Source code ↗"))),
  div(class="wrap",
    div(class="intro",div(h1(headline),p(subtitle)),uiOutput("source_label")),
    div(class="layout",
      tags$aside(
        h3("Data source"),
        tags$label(class="action upload", "Upload CSV",tags$input(id="localcsv",type="file",accept=".csv,text/csv")),
        div(class="links",report_link(example,"Sample CSV",paste0(brand,"-sample.csv")),actionLink("reset","Reset")),
        p(class="note",schema),
        tags$hr(),h3("Explore"),controls,
        div(class="notice","Files are processed in this session. Use up to 5,000 rows and 1 MB.")),
      tags$main(uiOutput("dashboard"))),
    div(class="foot", "Built with R and Shiny", span("Sample data is synthetic.")))
)
server <- function(input,output,session) {
  data <- reactiveVal(example)
  label <- reactiveVal("Sample data")
  problem <- reactiveVal("")
  observeEvent(input$upload,{
    tryCatch({
      if(!is.null(input$upload$error)) stop(input$upload$error)
      d <- parse_data(input$upload$text)
      data(d)
      label(input$upload$name)
      problem("")
    },error=function(e) problem(conditionMessage(e)))
  })
  observeEvent(input$reset,{
    data(example)
    label("Sample data")
    problem("")
    reset_inputs(session)
  })
  extra_server(input,output,session,data)
  output$source_label <- renderUI(div(class="chip",label()))
  output$dashboard <- renderUI({
    if(nzchar(problem())) return(panel("Check your file",p(problem()),p("Choose another CSV or reset to the sample.")))
    tryCatch({
      result <- analyze(data(),input)
      tagList(result$top,panel(result$title,result$graphic,p(class="note",result$caption)),
        div(class="panel",div(class="rowhead",h3(result$table_title),report_link(result$rows,"Export CSV",paste0(brand,"-report.csv"))),
          grid_table(result$rows),p(class="note",paste("Showing",min(12,nrow(result$rows)),"of",nrow(result$rows),"rows."))))
    },error=function(e) {
      if(inherits(e,"shiny.silent.error")) stop(e)
      panel("Adjust your selection",p(conditionMessage(e)))
    })
  })
}
shinyApp(ui,server)
