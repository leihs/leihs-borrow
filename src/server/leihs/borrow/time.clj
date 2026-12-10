(ns leihs.borrow.time
  (:require [java-time.api :as java-time]
            [leihs.core.time-zone :as tz])
  (:import [java.time.format DateTimeFormatter]))

(defn now []
  (java-time/local-date-time (java-time/instant) "UTC"))

(defn past-date? [tx date]
  (java-time/after?
   (tz/today tx)
   (java-time/local-date DateTimeFormatter/ISO_LOCAL_DATE (.toString date))))
