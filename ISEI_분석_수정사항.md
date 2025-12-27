# ISEI 분석 코드 수정사항

## 📋 개요
원본 R 스크립트의 문제점을 수정하고 개선된 버전을 작성했습니다.

---

## ⚠️ 주요 문제점

### 1. **중복 코드**
- `df_s_6`, `df_p_6` 등이 여러 번 재정의됨
- 같은 데이터를 반복해서 읽고 처리
- 진로성숙도 계산이 여러 곳에서 중복

### 2. **누락된 변수**
- `achievement_w6` (6월 모의고사 성적)가 최종 병합에서 누락됨
- 회귀분석에서 사용되지만 데이터 병합 단계에서 제외됨

### 3. **파일 경로 문제**
- 하드코딩된 절대 경로 (`/Users/suyoung/Documents/...`)
- 다른 환경에서 실행 시 모든 경로를 수동으로 수정해야 함

### 4. **논리 흐름 문제**
- 스크립트가 여러 섹션으로 나뉘어 있고 일관성 부족
- 일부 분석(예: 사교육비 분포 비교)이 중간에 갑자기 삽입됨
- 변수 생성 순서가 비논리적

### 5. **변수 타입 처리 불일치**
- 일부는 `as.numeric()`, 일부는 `as.numeric(as.character())`
- 라벨 정보 제거가 일관성 없이 수행됨

---

## ✅ 수정 내용

### 1. **코드 구조 개선**
```r
# 경로를 상단에 변수로 정의
DATA_DIR <- "/Users/suyoung/Documents/KELS data"
RESEARCH_DIR <- "/Users/suyoung/Documents/Research/CIES 2026"
```

**장점:**
- 사용자는 두 줄만 수정하면 전체 스크립트 실행 가능
- 경로 관리가 용이함

### 2. **논리적 순서로 재구성**
```
1. 종속변수 (ISEI)
2. 6차 학생 데이터 (성별, 교육포부, 진로성숙도)
3. 6차 학부모 데이터 (교육기대, 소득, 사교육)
4. 6차 성적 데이터 (6월 모의고사) ← 추가됨!
5. 1차 기초 데이터 (부모 교육, 기초학력)
6. 데이터 병합
7. 기술통계
8. 상관관계
9. 회귀분석
10. 상호작용 효과
```

### 3. **누락 변수 추가**
```r
# df_a_6 (성적 데이터)를 병합에 포함
full_data <- df_isei %>%
  inner_join(df_s_6, by = "L2SID") %>%
  inner_join(df_p_6, by = "L2SID") %>%
  inner_join(df_a_6, by = "L2SID") %>%  # ← 이 줄이 누락되어 있었음!
  inner_join(df_w1_p, by = "L2SID") %>%
  inner_join(df_w1_s, by = "L2SID")
```

### 4. **중복 제거**
- 각 데이터셋을 **한 번만** 읽고 처리
- 변수 생성 로직을 한 곳에 집중
- 진로성숙도 계산을 한 번만 수행

### 5. **출력 메시지 개선**
```r
cat("\n", rep("=", 70), "\n")
cat("[섹션 번호] 섹션 제목\n")
cat(rep("=", 70), "\n")
```

**장점:**
- 가독성 향상
- 진행 상황을 명확히 파악 가능

### 6. **변수명 일관성**
| 원본 | 수정 |
|------|------|
| `step1`, `step2`, `step3` | `m1`, `m2`, `m3` |
| `final_analysis_data` | `final_data` |
| 불일치하는 변수 선택 | 모든 모델에서 동일한 변수 사용 |

---

## 🔍 회귀모델 수정사항

### Model 3 변수 정렬
**원본:**
```r
lm(isei_score ~ private_yn + gender_female + paredu_year + ln_income_w6 +
   ability_w1 + career_maturity + s_edu_exp + p_edu_exp,  # achievement_w6 누락!
   data = final_analysis_data)
```

**수정:**
```r
lm(isei_score ~ private_yn + gender_female + paredu_year + ln_income_w6 +
   ability_w1 + career_maturity + s_edu_exp + p_edu_exp + achievement_w6,
   data = final_data)
```

### 상호작용 모델
- 모든 통제변수 포함
- `achievement_w6` 추가

---

## 📊 추가된 진단 기능

### 1. **결측치 진단**
```r
na_count <- colSums(is.na(full_data))
print(sort(na_count[na_count > 0], decreasing = TRUE))
```

### 2. **특수 코드 확인**
```r
isei_special <- df_isei %>%
  filter(isei_score >= 9994 & isei_score <= 9999) %>%
  group_by(isei_score) %>%
  tally()
```

### 3. **왜도 비교**
```r
cat("원본 왜도:", round(psych::describe(df_p_6$private_cost)$skew, 2), "\n")
cat("로그 왜도:", round(psych::describe(df_p_6$ln_sedu)$skew, 2), "\n")
```

---

## 🚀 사용 방법

### 1. 경로 수정
스크립트 상단에서 두 줄만 수정하세요:
```r
DATA_DIR <- "/Users/suyoung/Documents/KELS data"  # ← 여기
RESEARCH_DIR <- "/Users/suyoung/Documents/Research/CIES 2026"  # ← 여기
```

### 2. 실행
```r
source("isei_analysis_cleaned.R")
```

---

## ⚡ 주요 개선 효과

| 항목 | 원본 | 수정 |
|------|------|------|
| 코드 줄 수 | ~500줄 | ~350줄 |
| 중복 코드 | 많음 | 없음 |
| 데이터 로딩 횟수 | 10+회 | 6회 |
| 변수 재정의 | 다수 | 없음 |
| 누락 변수 | 1개 | 0개 |
| 경로 수정 지점 | 6+곳 | 2곳 |

---

## ⚠️ 주의사항

### 1. 파일 경로 확인
수정된 스크립트를 실행하기 전에 다음 파일이 존재하는지 확인하세요:
- `KELS_Coding_08_23_25_coded_v2.xlsx`
- `L2Y6S_Student.dta`
- `L2Y6P_학부모.dta`
- `L2Y6A_학생평가.dta`
- `L2Y1P.dta`
- `L2Y1S.dta`

### 2. 패키지 설치
필요한 패키지가 설치되어 있는지 확인하세요:
```r
install.packages(c("readxl", "haven", "dplyr", "psych", "stargazer",
                   "ggplot2", "gridExtra", "corrplot", "sjPlot"))
```

### 3. 인코딩 문제
한글 파일명이 포함된 경우 R 인코딩 설정을 확인하세요:
```r
Sys.setlocale("LC_ALL", "Korean")  # Windows
# 또는
Sys.setlocale("LC_ALL", "ko_KR.UTF-8")  # Mac/Linux
```

---

## 📝 결과 해석 가이드

### Model 1
- **목적:** 사교육 참여의 기본 효과
- **통제:** 성별만

### Model 2
- **목적:** 가정 배경을 통제했을 때 사교육 효과
- **통제:** 성별 + 부모 교육 + 가구소득

### Model 3
- **목적:** 개인 특성까지 모두 통제한 순효과
- **통제:** 성별 + 가정 배경 + 기초학력 + 진로성숙도 + 교육포부 + 학업성취

### Model 4 (상호작용)
- **목적:** 사교육 효과가 소득 수준에 따라 다른지 검증
- **해석:** `private_yn:ln_income_w6` 계수의 유의성 확인

---

## 📧 문의
수정된 코드에서 에러가 발생하면:
1. 파일 경로가 올바른지 확인
2. 모든 필요한 패키지가 설치되었는지 확인
3. 데이터 파일의 변수명이 변경되지 않았는지 확인

---

**작성일:** 2025-12-27
**파일명:** `isei_analysis_cleaned.R`
