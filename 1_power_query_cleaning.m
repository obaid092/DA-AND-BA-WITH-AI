// Power BI > Home > Transform data > New Source > Blank Query > Advanced Editor > paste this.
// Change the file path below to where you saved customer_churn_raw_5000.csv
let
    Source  = Csv.Document(File.Contents("C:\Data\customer_churn_raw_5000.csv"),[Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Typed   = Table.TransformColumnTypes(Headers,{{"Age", type number},{"SeniorCitizen", Int64.Type},{"TenureMonths", Int64.Type},
              {"MonthlyCharges", type number},{"TotalCharges", type number},{"DataUsageGB", type number},{"SupportCalls", Int64.Type}}),

    // 1. remove exact duplicate rows
    NoDups  = Table.Distinct(Typed),

    // 2. fix inconsistent text (case, trailing spaces)
    FixText = Table.TransformColumns(NoDups,{
                {"PaymentMethod", each Text.Trim(_), type text},
                {"Gender",        each Text.Proper(Text.Trim(_)), type text},
                {"Contract",      each let t = Text.Lower(Text.Trim(_)) in
                                       if t = "month-to-month" then "Month-to-month"
                                       else if t = "one year" then "One year" else "Two year", type text}}),

    // 3. outliers: MonthlyCharges above 200 are entry errors -> set to null (imputed next)
    FixOut  = Table.TransformColumns(FixText,{{"MonthlyCharges", each if _ <> null and _ > 200 then null else _, type nullable number}}),

    // 4. impute missing values (median for numbers, most frequent value for City)
    MedAge  = List.Median(List.RemoveNulls(FixOut[Age])),
    MedMon  = List.Median(List.RemoveNulls(FixOut[MonthlyCharges])),
    MedGB   = List.Median(List.RemoveNulls(FixOut[DataUsageGB])),
    CityTop = Table.Group(Table.SelectRows(FixOut, each [City] <> null and [City] <> ""), {"City"}, {{"n", each Table.RowCount(_), Int64.Type}}),
    ModeCity= Table.Sort(CityTop,{{"n", Order.Descending}}){0}[City],
    Imp     = Table.TransformColumns(FixOut,{
                {"Age",            each if _ = null then MedAge else _, type number},
                {"MonthlyCharges", each if _ = null then MedMon else _, type number},
                {"DataUsageGB",    each if _ = null then MedGB  else _, type number},
                {"City",           each if _ = null or _ = "" then ModeCity else _, type text}}),
    // TotalCharges missing -> MonthlyCharges x Tenure
    TotFix  = Table.AddColumn(Imp, "TotalChargesClean", each if [TotalCharges] = null then Number.Round([MonthlyCharges]*[TenureMonths],2) else [TotalCharges], type number),
    DropOld = Table.RemoveColumns(TotFix,{"TotalCharges"}),
    Renamed = Table.RenameColumns(DropOld,{{"TotalChargesClean","TotalCharges"}}),

    // 5. feature engineering
    AvgSpend  = Table.AddColumn(Renamed,"AvgMonthlySpend", each Number.Round([TotalCharges]/List.Max({[TenureMonths],1}),2), type number),
    TenureGrp = Table.AddColumn(AvgSpend,"TenureGroup", each if [TenureMonths]<=12 then "0-12" else if [TenureMonths]<=24 then "13-24" else if [TenureMonths]<=48 then "25-48" else "49-72", type text),
    AgeGrp    = Table.AddColumn(TenureGrp,"AgeGroup", each if [Age]<=30 then "18-30" else if [Age]<=45 then "31-45" else if [Age]<=60 then "46-60" else "61+", type text),
    ChurnFlag = Table.AddColumn(AgeGrp,"ChurnFlag", each if [Churn]="Yes" then 1 else 0, Int64.Type)
in
    ChurnFlag
