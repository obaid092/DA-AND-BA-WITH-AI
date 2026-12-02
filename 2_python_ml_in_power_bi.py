# Power BI ML step. In Power Query: Transform > Run Python script, paste this.
# (Requires Python installed + pandas, scikit-learn; set path in File > Options > Python scripting.)
# 'dataset' is the cleaned table from step 1. The output table 'scored' gets ChurnProbability, PredictedChurn, RiskSegment.
import pandas as pd, numpy as np
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.linear_model import LogisticRegression

d = dataset.copy()
cat = ["Gender","Partner","Dependents","City","Contract","PaymentMethod","PaperlessBilling",
       "InternetService","OnlineSecurity","TechSupport","StreamingTV"]
num = ["Age","TenureMonths","MonthlyCharges","TotalCharges","DataUsageGB","SupportCalls","AvgMonthlySpend"]
X = pd.get_dummies(d[cat+num], columns=cat, drop_first=True)
y = d["ChurnFlag"]
Xtr, Xte, ytr, yte = train_test_split(X, y, test_size=0.2, random_state=42, stratify=y)
sc = StandardScaler().fit(Xtr[num])
Xs = X.copy(); Xs[num] = sc.transform(X[num])
Xtr_s = Xtr.copy(); Xtr_s[num] = sc.transform(Xtr[num])
model = LogisticRegression(max_iter=2000).fit(Xtr_s, ytr)
d["ChurnProbability"] = model.predict_proba(Xs)[:,1].round(4)
d["PredictedChurn"] = np.where(d["ChurnProbability"]>=0.5,"Yes","No")
d["RiskSegment"] = pd.cut(d["ChurnProbability"],[-.01,.3,.6,1.01],labels=["Low","Medium","High"]).astype(str)
scored = d
